import 'dart:convert';
import 'dart:io';

// Startup sweeps run asynchronously after the first frame off the input and UI
// hot paths. Async I/O is intentional so scanning transfer storage never stalls
// rendering or cursor dispatch.
// ignore_for_file: avoid_slow_async_io

import 'package:meta/meta.dart';
import 'package:rl_core/rl_core.dart';

final Log _log = Log.scoped('transfer.janitor');

/// Summary of entries removed during a [TransferJanitor] pass.
@immutable
final class TransferJanitorReport {
  const TransferJanitorReport({
    this.removedDirectories = 0,
    this.removedFiles = 0,
    this.reclaimedBytes = 0,
  });

  static const TransferJanitorReport empty = TransferJanitorReport();

  /// Number of transfer or picker directories deleted.
  final int removedDirectories;

  /// Number of standalone files deleted (stray manifest temps or picker copies).
  final int removedFiles;

  /// Total bytes of regular files reclaimed (best effort).
  final int reclaimedBytes;

  bool get isEmpty => removedDirectories == 0 && removedFiles == 0;

  TransferJanitorReport operator +(TransferJanitorReport other) =>
      TransferJanitorReport(
        removedDirectories: removedDirectories + other.removedDirectories,
        removedFiles: removedFiles + other.removedFiles,
        reclaimedBytes: reclaimedBytes + other.reclaimedBytes,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransferJanitorReport &&
          other.removedDirectories == removedDirectories &&
          other.removedFiles == removedFiles &&
          other.reclaimedBytes == reclaimedBytes;

  @override
  int get hashCode =>
      Object.hash(removedDirectories, removedFiles, reclaimedBytes);

  @override
  String toString() =>
      'TransferJanitorReport(removedDirectories: $removedDirectories, '
      'removedFiles: $removedFiles, reclaimedBytes: $reclaimedBytes)';
}

/// Pure-Dart cleanup for stale partial transfers and iOS picker temp copies.
///
/// Designed to run once after the first frame on launch in both mobile and
/// desktop apps without blocking startup. Only entries inside
/// `.remotelink-partials` (for [sweep]) or matching iOS picker temp patterns
/// (for [sweepPickerTemp]) are ever touched — completed downloads, identity
/// keys, trust stores, and settings are never inspected or modified.
abstract final class TransferJanitor {
  /// Default resume window after which incomplete partial transfers are swept.
  static const Duration defaultMaxAge = Duration(hours: 24);

  /// Default lifetime for iOS picker temp copies (`image_picker_*`, `*-Inbox`).
  static const Duration defaultPickerTempMaxAge = Duration(hours: 1);

  /// Hidden directory under a transfer storage root holding partial transfers.
  static const String partialsDirectoryName = '.remotelink-partials';

  static const String _manifestFileName = 'manifest.json';
  static const String _manifestTempPrefix = 'manifest.json.tmp';
  static const String _imagePickerPrefix = 'image_picker_';
  static const String _inboxSuffix = '-Inbox';

  /// Sweeps stale or empty transfer directories and stray manifest temp files
  /// under `<root>/.remotelink-partials` (or directly under [root] if [root] is
  /// itself `.remotelink-partials`).
  ///
  /// Only fresh, non-empty partial transfers survive. Any files sitting beside
  /// `.remotelink-partials` — including completed downloads, kept files,
  /// identity keys, trust stores, and settings — are never touched.
  static Future<TransferJanitorReport> sweep(
    Directory root, [
    Duration maxAge = defaultMaxAge,
    DateTime? now,
  ]) async {
    if (maxAge.isNegative) {
      throw ArgumentError.value(maxAge, 'maxAge', 'must not be negative');
    }

    final effectiveNow = now ?? DateTime.now();
    final cutoff = effectiveNow.subtract(maxAge);

    final isPartialsRoot = _basename(root.path) == partialsDirectoryName;
    final rootType = await FileSystemEntity.type(
      root.path,
      followLinks: !isPartialsRoot,
    );
    if (rootType != FileSystemEntityType.directory) {
      return TransferJanitorReport.empty;
    }

    final String canonicalRoot;
    try {
      canonicalRoot = await root.resolveSymbolicLinks();
    } on FileSystemException {
      return TransferJanitorReport.empty;
    }

    final partialsRoot = isPartialsRoot
        ? Directory(canonicalRoot)
        : Directory(_join(canonicalRoot, partialsDirectoryName));
    final partialsType = await FileSystemEntity.type(
      partialsRoot.path,
      followLinks: false,
    );
    if (partialsType != FileSystemEntityType.directory) {
      return TransferJanitorReport.empty;
    }

    final String canonicalPartials;
    try {
      canonicalPartials = await partialsRoot.resolveSymbolicLinks();
    } on FileSystemException {
      return TransferJanitorReport.empty;
    }
    if (!_isInside(canonicalPartials, canonicalRoot)) {
      return TransferJanitorReport.empty;
    }

    var removedDirectories = 0;
    var removedFiles = 0;
    var reclaimedBytes = 0;

    final List<FileSystemEntity> entries;
    try {
      entries =
          await Directory(canonicalPartials).list(followLinks: false).toList();
    } on Object catch (error) {
      _log.debug(() => 'could not list partials root: $error');
      return TransferJanitorReport.empty;
    }

    for (final entity in entries) {
      try {
        final type = await FileSystemEntity.type(
          entity.path,
          followLinks: false,
        );
        if (type == FileSystemEntityType.link) continue;

        if (type == FileSystemEntityType.file) {
          if (!_isStrayManifestTempFile(_basename(entity.path))) continue;
          final file = entity as File;
          final canonical = await file.resolveSymbolicLinks();
          if (!_isInside(canonical, canonicalPartials)) continue;
          final stat = await file.stat();
          await file.delete();
          removedFiles++;
          reclaimedBytes += stat.size;
          continue;
        }

        if (type != FileSystemEntityType.directory) continue;

        final transferDir = entity as Directory;
        final canonicalDir = await transferDir.resolveSymbolicLinks();
        if (!_isInside(canonicalDir, canonicalPartials)) continue;

        final scan = await _scanTransferDirectory(transferDir, canonicalDir);

        var isEmptyTransfer = scan.otherFiles.isEmpty;
        if (!isEmptyTransfer && scan.manifestFile != null) {
          if (await _isEmptyManifest(scan.manifestFile!)) {
            isEmptyTransfer = true;
          }
        }

        var isExpired = false;
        if (!isEmptyTransfer) {
          final latestModified = _latestModified(scan.otherFiles);
          isExpired = latestModified.isBefore(cutoff);
        }

        if (isEmptyTransfer || isExpired) {
          final bytes =
              _sumBytes(scan.strayTempFiles) + _sumBytes(scan.otherFiles);
          await transferDir.delete(recursive: true);
          removedDirectories++;
          reclaimedBytes += bytes;
        } else {
          for (final (tmpFile, stat) in scan.strayTempFiles) {
            await tmpFile.delete();
            removedFiles++;
            reclaimedBytes += stat.size;
          }
        }
      } on Object catch (error) {
        _log.debug(() => 'could not sweep transfer entry: $error');
      }
    }

    return TransferJanitorReport(
      removedDirectories: removedDirectories,
      removedFiles: removedFiles,
      reclaimedBytes: reclaimedBytes,
    );
  }

  /// Sweeps iOS picker temporary copies (`image_picker_*` and `*-Inbox`) under
  /// [tempDirectory] that are older than [maxAge].
  ///
  /// Only entries matching those picker prefixes/suffixes are inspected; every
  /// other entry in [tempDirectory] is left untouched.
  static Future<TransferJanitorReport> sweepPickerTemp(
    Directory tempDirectory, [
    Duration maxAge = defaultPickerTempMaxAge,
    DateTime? now,
  ]) async {
    if (maxAge.isNegative) {
      throw ArgumentError.value(maxAge, 'maxAge', 'must not be negative');
    }

    final effectiveNow = now ?? DateTime.now();
    final cutoff = effectiveNow.subtract(maxAge);

    final rootType = await FileSystemEntity.type(tempDirectory.path);
    if (rootType != FileSystemEntityType.directory) {
      return TransferJanitorReport.empty;
    }

    final String canonicalTemp;
    try {
      canonicalTemp = await tempDirectory.resolveSymbolicLinks();
    } on FileSystemException {
      return TransferJanitorReport.empty;
    }

    final List<FileSystemEntity> entries;
    try {
      entries =
          await Directory(canonicalTemp).list(followLinks: false).toList();
    } on Object catch (error) {
      _log.debug(() => 'could not list picker temp directory: $error');
      return TransferJanitorReport.empty;
    }

    var removedDirectories = 0;
    var removedFiles = 0;
    var reclaimedBytes = 0;

    for (final entity in entries) {
      try {
        final type = await FileSystemEntity.type(
          entity.path,
          followLinks: false,
        );
        if (type == FileSystemEntityType.link) continue;

        final name = _basename(entity.path);
        if (name.startsWith(_imagePickerPrefix)) {
          if (type == FileSystemEntityType.file) {
            final file = entity as File;
            final canonical = await file.resolveSymbolicLinks();
            if (!_isInside(canonical, canonicalTemp)) continue;
            final stat = await file.stat();
            if (stat.modified.isBefore(cutoff)) {
              await file.delete();
              removedFiles++;
              reclaimedBytes += stat.size;
            }
          } else if (type == FileSystemEntityType.directory) {
            final dir = entity as Directory;
            final canonical = await dir.resolveSymbolicLinks();
            if (!_isInside(canonical, canonicalTemp)) continue;
            final summary = await _inspectSubtree(dir, canonical);
            if (summary.latestModified.isBefore(cutoff)) {
              await dir.delete(recursive: true);
              removedDirectories++;
              reclaimedBytes += summary.totalBytes;
            }
          }
          continue;
        }

        if (name.endsWith(_inboxSuffix) &&
            type == FileSystemEntityType.directory) {
          final inboxDir = entity as Directory;
          final canonicalInbox = await inboxDir.resolveSymbolicLinks();
          if (!_isInside(canonicalInbox, canonicalTemp)) continue;

          // Capture mtime before unlinking children: deleting a file updates
          // its parent directory's mtime to real wall-clock time on POSIX.
          final inboxStat = await inboxDir.stat();
          final children = await inboxDir.list(followLinks: false).toList();

          var removedAny = false;
          var keptAny = false;

          for (final child in children) {
            try {
              final childType = await FileSystemEntity.type(
                child.path,
                followLinks: false,
              );
              if (childType == FileSystemEntityType.link) {
                keptAny = true;
                continue;
              }
              if (childType == FileSystemEntityType.file) {
                final file = child as File;
                final canonical = await file.resolveSymbolicLinks();
                if (!_isInside(canonical, canonicalInbox)) {
                  keptAny = true;
                  continue;
                }
                final stat = await file.stat();
                if (stat.modified.isBefore(cutoff)) {
                  await file.delete();
                  removedFiles++;
                  reclaimedBytes += stat.size;
                  removedAny = true;
                } else {
                  keptAny = true;
                }
              } else if (childType == FileSystemEntityType.directory) {
                final subDir = child as Directory;
                final canonical = await subDir.resolveSymbolicLinks();
                if (!_isInside(canonical, canonicalInbox)) {
                  keptAny = true;
                  continue;
                }
                final summary = await _inspectSubtree(subDir, canonical);
                if (summary.latestModified.isBefore(cutoff)) {
                  await subDir.delete(recursive: true);
                  removedDirectories++;
                  reclaimedBytes += summary.totalBytes;
                  removedAny = true;
                } else {
                  keptAny = true;
                }
              }
            } on Object catch (error) {
              keptAny = true;
              _log.debug(() => 'could not sweep inbox entry: $error');
            }
          }

          if (!keptAny && (removedAny || inboxStat.modified.isBefore(cutoff))) {
            final remaining = await inboxDir.list(followLinks: false).toList();
            if (remaining.isEmpty) {
              await inboxDir.delete();
              removedDirectories++;
            }
          }
        }
      } on Object catch (error) {
        _log.debug(() => 'could not sweep picker temp entry: $error');
      }
    }

    return TransferJanitorReport(
      removedDirectories: removedDirectories,
      removedFiles: removedFiles,
      reclaimedBytes: reclaimedBytes,
    );
  }
}

final class _TransferDirScan {
  const _TransferDirScan({
    required this.strayTempFiles,
    required this.otherFiles,
    required this.manifestFile,
  });

  final List<(File, FileStat)> strayTempFiles;
  final List<(File, FileStat)> otherFiles;
  final File? manifestFile;
}

Future<_TransferDirScan> _scanTransferDirectory(
  Directory directory,
  String canonicalDir,
) async {
  final strayTempFiles = <(File, FileStat)>[];
  final otherFiles = <(File, FileStat)>[];
  File? manifestFile;

  Future<void> walk(Directory current, {required bool isTopLevel}) async {
    await for (final entity in current.list(followLinks: false)) {
      final type = await FileSystemEntity.type(
        entity.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.link) continue;

      if (type == FileSystemEntityType.file) {
        final file = entity as File;
        final canonical = await file.resolveSymbolicLinks();
        if (!_isInside(canonical, canonicalDir)) continue;
        final stat = await file.stat();
        final name = _basename(file.path);
        if (_isStrayManifestTempFile(name)) {
          strayTempFiles.add((file, stat));
        } else {
          if (isTopLevel && name == TransferJanitor._manifestFileName) {
            manifestFile = file;
          }
          otherFiles.add((file, stat));
        }
      } else if (type == FileSystemEntityType.directory) {
        final subDir = entity as Directory;
        final canonical = await subDir.resolveSymbolicLinks();
        if (!_isInside(canonical, canonicalDir)) continue;
        await walk(subDir, isTopLevel: false);
      }
    }
  }

  await walk(directory, isTopLevel: true);
  return _TransferDirScan(
    strayTempFiles: strayTempFiles,
    otherFiles: otherFiles,
    manifestFile: manifestFile,
  );
}

final class _SubtreeSummary {
  const _SubtreeSummary({
    required this.latestModified,
    required this.totalBytes,
  });

  final DateTime latestModified;
  final int totalBytes;
}

Future<_SubtreeSummary> _inspectSubtree(
  Directory directory,
  String canonicalDir,
) async {
  DateTime? latestFileModified;
  var totalBytes = 0;

  Future<void> walk(Directory current) async {
    await for (final entity in current.list(followLinks: false)) {
      final type = await FileSystemEntity.type(
        entity.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.link) continue;

      if (type == FileSystemEntityType.file) {
        final file = entity as File;
        final canonical = await file.resolveSymbolicLinks();
        if (!_isInside(canonical, canonicalDir)) continue;
        final stat = await file.stat();
        totalBytes += stat.size;
        if (latestFileModified == null ||
            stat.modified.isAfter(latestFileModified!)) {
          latestFileModified = stat.modified;
        }
      } else if (type == FileSystemEntityType.directory) {
        final subDir = entity as Directory;
        final canonical = await subDir.resolveSymbolicLinks();
        if (!_isInside(canonical, canonicalDir)) continue;
        await walk(subDir);
      }
    }
  }

  await walk(directory);
  final latest = latestFileModified ?? (await directory.stat()).modified;
  return _SubtreeSummary(latestModified: latest, totalBytes: totalBytes);
}

Future<bool> _isEmptyManifest(File file) async {
  try {
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, Object?>) return false;
    final files = decoded['files'];
    return files is List<Object?> && files.isEmpty;
  } on Object {
    return false;
  }
}

bool _isStrayManifestTempFile(String name) =>
    name == TransferJanitor._manifestTempPrefix ||
    name.startsWith('${TransferJanitor._manifestTempPrefix}-');

DateTime _latestModified(List<(File, FileStat)> files) {
  var latest = files.first.$2.modified;
  for (var i = 1; i < files.length; i++) {
    final modified = files[i].$2.modified;
    if (modified.isAfter(latest)) latest = modified;
  }
  return latest;
}

int _sumBytes(List<(File, FileStat)> files) =>
    files.fold(0, (total, entry) => total + entry.$2.size);

String _basename(String path) {
  var end = path.length;
  while (end > 0 && (path[end - 1] == '/' || path[end - 1] == r'\')) {
    end--;
  }
  if (end == 0) return '';
  final trimmed = path.substring(0, end);
  final slash = trimmed.lastIndexOf('/');
  final backslash = trimmed.lastIndexOf(r'\');
  final index = slash > backslash ? slash : backslash;
  return index < 0 ? trimmed : trimmed.substring(index + 1);
}

String _join(String parent, String child) {
  if (parent.endsWith('/') || parent.endsWith(r'\')) {
    return '$parent$child';
  }
  return '$parent${Platform.pathSeparator}$child';
}

bool _isInside(String candidate, String root) {
  if (candidate == root) return true;
  final prefix = (root.endsWith('/') || root.endsWith(r'\'))
      ? root
      : '$root${Platform.pathSeparator}';
  return candidate.startsWith(prefix);
}
