import 'dart:convert';
import 'dart:io';

import 'package:rl_core/rl_core.dart';
import 'package:rl_transport/rl_transport.dart';
import 'package:test/test.dart';

void main() {
  late Directory sandbox;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('rl_janitor_test_');
  });

  tearDown(() async {
    if (sandbox.existsSync()) {
      await sandbox.delete(recursive: true);
    }
  });

  group('TransferJanitor.sweep', () {
    test(
      'with fake clock and seeded tree, only fresh non-empty transfers survive '
      'and identity, trust store, and settings are never touched',
      () async {
        final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 12, 0));
        final now = clock.now();
        final root = Directory('${sandbox.path}/storage')..createSync();
        final partials = Directory(
          '${root.path}/${TransferJanitor.partialsDirectoryName}',
        )..createSync();

        // Sensitive state and completed user files sitting in root, all 30 days
        // old — none of these may ever be modified or removed.
        final veryOld = now.subtract(const Duration(days: 30));
        final protectedFiles = <File>[
          _writeFile('${root.path}/identity.key', 'private-key', veryOld),
          _writeFile('${root.path}/trusted.json', '{"peers":[]}', veryOld),
          _writeFile('${root.path}/settings.json', '{"keep":true}', veryOld),
          _writeFile(
            '${root.path}/remotelink.identity.private',
            'mobile-key',
            veryOld,
          ),
          _writeFile(
            '${root.path}/remotelink.trust.peers',
            '[]',
            veryOld,
          ),
          _writeFile(
            '${root.path}/remotelink.settings.pointer',
            '{}',
            veryOld,
          ),
          _writeFile('${root.path}/report.pdf', 'completed-download', veryOld),
          _writeFile('${root.path}/received/photo.jpg', 'kept-media', veryOld),
        ];

        // 1. Empty transfer directory -> swept.
        final emptyDir = Directory('${partials.path}/t-empty')..createSync();

        // 2. Transfer directory containing only a stray manifest temp file ->
        //    effectively empty -> swept.
        final onlyTmpDir = Directory('${partials.path}/t-only-tmp')
          ..createSync();
        _writeFile(
          '${onlyTmpDir.path}/manifest.json.tmp-1000',
          '{"partial":true}',
          now.subtract(const Duration(minutes: 5)),
        );

        // 3. Committed/pre-B2 directory whose manifest has zero files -> swept
        //    even though its timestamp is fresh.
        final emptyManifestDir = Directory('${partials.path}/t-empty-manifest')
          ..createSync();
        _writeFile(
          '${emptyManifestDir.path}/manifest.json',
          _manifestJson(transferId: 't-empty-manifest', fileCount: 0),
          now.subtract(const Duration(minutes: 2)),
        );

        // 4. Expired non-empty transfer (24 h + 1 s old) -> swept.
        final expiredDir = Directory('${partials.path}/t-expired')
          ..createSync();
        final expiredTime = now.subtract(
          const Duration(hours: 24, seconds: 1),
        );
        _writeFile(
          '${expiredDir.path}/manifest.json',
          _manifestJson(transferId: 't-expired', fileCount: 1),
          expiredTime,
        );
        _writeFile('${expiredDir.path}/a.part', 'stale-bytes', expiredTime);

        // 5. Exact 24 h boundary (not strictly older than maxAge) -> survives.
        final boundaryDir = Directory('${partials.path}/t-boundary')
          ..createSync();
        final boundaryTime = now.subtract(const Duration(hours: 24));
        _writeFile(
          '${boundaryDir.path}/manifest.json',
          _manifestJson(transferId: 't-boundary', fileCount: 1),
          boundaryTime,
        );
        _writeFile('${boundaryDir.path}/b.part', 'boundary', boundaryTime);

        // 6. Fresh non-empty transfer -> survives intact.
        final freshDir = Directory('${partials.path}/t-fresh')..createSync();
        final freshTime = now.subtract(const Duration(hours: 1));
        _writeFile(
          '${freshDir.path}/manifest.json',
          _manifestJson(transferId: 't-fresh', fileCount: 1),
          freshTime,
        );
        _writeFile('${freshDir.path}/c.part', 'fresh-bytes', freshTime);

        // 7. Fresh non-empty transfer with stray manifest temp files -> dir and
        //    transfer files survive, stray temp files are deleted.
        final freshWithTmpDir = Directory('${partials.path}/t-fresh-tmp')
          ..createSync();
        _writeFile(
          '${freshWithTmpDir.path}/manifest.json',
          _manifestJson(transferId: 't-fresh-tmp', fileCount: 1),
          freshTime,
        );
        _writeFile('${freshWithTmpDir.path}/d.part', 'keep-me', freshTime);
        final nestedStrayTmp = _writeFile(
          '${freshWithTmpDir.path}/manifest.json.tmp-987654',
          'interrupted-write',
          now.subtract(const Duration(minutes: 10)),
        );
        final plainStrayTmp = _writeFile(
          '${freshWithTmpDir.path}/manifest.json.tmp',
          'interrupted-plain',
          now.subtract(const Duration(minutes: 10)),
        );

        // 8. Resumed transfer: manifest is older than 24 h, but partial chunk
        //    was written recently -> survives based on newest activity.
        final resumedDir = Directory('${partials.path}/t-resumed')
          ..createSync();
        _writeFile(
          '${resumedDir.path}/manifest.json',
          _manifestJson(transferId: 't-resumed', fileCount: 1),
          now.subtract(const Duration(hours: 30)),
        );
        _writeFile(
          '${resumedDir.path}/e.part',
          'recent-chunk',
          now.subtract(const Duration(minutes: 5)),
        );

        // 9. Stray manifest temp file directly inside `.remotelink-partials`.
        final topLevelStrayTmp = _writeFile(
          '${partials.path}/manifest.json.tmp-42',
          'stray-top',
          now.subtract(const Duration(minutes: 1)),
        );

        final report = await TransferJanitor.sweep(
          root,
          const Duration(hours: 24),
          clock.now(),
        );

        expect(report.removedDirectories, 4);
        expect(report.removedFiles, 3);
        expect(report.reclaimedBytes, greaterThan(0));

        expect(emptyDir.existsSync(), isFalse);
        expect(onlyTmpDir.existsSync(), isFalse);
        expect(emptyManifestDir.existsSync(), isFalse);
        expect(expiredDir.existsSync(), isFalse);
        expect(nestedStrayTmp.existsSync(), isFalse);
        expect(plainStrayTmp.existsSync(), isFalse);
        expect(topLevelStrayTmp.existsSync(), isFalse);

        // Only fresh, non-empty transfers survive.
        final remainingNames = partials
            .listSync()
            .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
            .toSet();
        expect(
          remainingNames,
          <String>{'t-boundary', 't-fresh', 't-fresh-tmp', 't-resumed'},
        );
        expect(
            File('${freshDir.path}/c.part').readAsStringSync(), 'fresh-bytes');
        expect(
          File('${freshWithTmpDir.path}/d.part').readAsStringSync(),
          'keep-me',
        );

        // Protected files outside `.remotelink-partials` are untouched.
        for (final file in protectedFiles) {
          expect(file.existsSync(), isTrue,
              reason: '${file.path} must survive');
        }
        expect(
          File('${root.path}/identity.key').readAsStringSync(),
          'private-key',
        );
        expect(
          File('${root.path}/trusted.json').readAsStringSync(),
          '{"peers":[]}',
        );
        expect(
          File('${root.path}/settings.json').readAsStringSync(),
          '{"keep":true}',
        );
      },
    );

    test(
        'advancing FakeClock past maxAge expires previously surviving transfer',
        () async {
      final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 10, 0));
      final root = Directory('${sandbox.path}/advance')..createSync();
      final transferDir = Directory(
        '${root.path}/${TransferJanitor.partialsDirectoryName}/t-live',
      )..createSync(recursive: true);

      _writeFile(
        '${transferDir.path}/manifest.json',
        _manifestJson(transferId: 't-live', fileCount: 1),
        clock.now(),
      );
      _writeFile('${transferDir.path}/f.part', 'payload', clock.now());

      clock.advance(const Duration(hours: 23));
      final first = await TransferJanitor.sweep(
        root,
        const Duration(hours: 24),
        clock.now(),
      );
      expect(first.isEmpty, isTrue);
      expect(transferDir.existsSync(), isTrue);

      clock.advance(const Duration(hours: 2));
      final second = await TransferJanitor.sweep(
        root,
        const Duration(hours: 24),
        clock.now(),
      );
      expect(second.removedDirectories, 1);
      expect(transferDir.existsSync(), isFalse);
    });

    test('accepts .remotelink-partials passed directly as root', () async {
      final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 12, 0));
      final partials = Directory(
        '${sandbox.path}/${TransferJanitor.partialsDirectoryName}',
      )..createSync(recursive: true);
      final emptyDir = Directory('${partials.path}/empty')..createSync();

      final report = await TransferJanitor.sweep(
        partials,
        TransferJanitor.defaultMaxAge,
        clock.now(),
      );

      expect(report.removedDirectories, 1);
      expect(emptyDir.existsSync(), isFalse);
    });

    test('returns empty report when root or partials directory is absent',
        () async {
      final missing = Directory('${sandbox.path}/does-not-exist');
      final report1 = await TransferJanitor.sweep(
        missing,
        TransferJanitor.defaultMaxAge,
        DateTime.utc(2026, 12, 17),
      );
      expect(report1, TransferJanitorReport.empty);
      expect(missing.existsSync(), isFalse);

      final emptyRoot = Directory('${sandbox.path}/no-partials')..createSync();
      final report2 = await TransferJanitor.sweep(
        emptyRoot,
        TransferJanitor.defaultMaxAge,
        DateTime.utc(2026, 12, 17),
      );
      expect(report2, TransferJanitorReport.empty);
    });

    test('never follows symlinks out of transfer storage', () async {
      final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 12, 0));
      final veryOld = clock.now().subtract(const Duration(days: 10));

      final outside = Directory('${sandbox.path}/outside')..createSync();
      final secret = _writeFile('${outside.path}/secret.txt', 'keep', veryOld);

      // Case 1: `.remotelink-partials` itself is a symlink to outside.
      final root1 = Directory('${sandbox.path}/root1')..createSync();
      await Link('${root1.path}/${TransferJanitor.partialsDirectoryName}')
          .create(outside.path);
      final report1 = await TransferJanitor.sweep(
        root1,
        const Duration(hours: 24),
        clock.now(),
      );
      expect(report1, TransferJanitorReport.empty);
      expect(secret.existsSync(), isTrue);

      // Case 2: entry inside `.remotelink-partials` is a symlink to outside.
      final root2 = Directory('${sandbox.path}/root2')..createSync();
      final partials2 = Directory(
        '${root2.path}/${TransferJanitor.partialsDirectoryName}',
      )..createSync();
      await Link('${partials2.path}/linked-dir').create(outside.path);
      final report2 = await TransferJanitor.sweep(
        root2,
        const Duration(hours: 24),
        clock.now(),
      );
      expect(report2, TransferJanitorReport.empty);
      expect(secret.existsSync(), isTrue);
    });

    test('rejects negative maxAge', () async {
      await expectLater(
        TransferJanitor.sweep(
          sandbox,
          const Duration(seconds: -1),
          DateTime.utc(2026, 12, 17),
        ),
        throwsArgumentError,
      );
    });
  });

  group('TransferJanitor.sweepPickerTemp', () {
    test(
      'removes image_picker_* and *-Inbox copies older than 1 h while sparing '
      'fresh copies and unrelated files',
      () async {
        final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 15, 0));
        final now = clock.now();
        final tmp = Directory('${sandbox.path}/ios-tmp')..createSync();

        final staleImage = _writeFile(
          '${tmp.path}/image_picker_AAA111.jpg',
          'old-photo',
          now.subtract(const Duration(minutes: 61)),
        );
        final boundaryImage = _writeFile(
          '${tmp.path}/image_picker_BBB222.mov',
          'exact-hour',
          now.subtract(const Duration(hours: 1)),
        );
        final freshImage = _writeFile(
          '${tmp.path}/image_picker_CCC333.png',
          'new-photo',
          now.subtract(const Duration(minutes: 20)),
        );

        // Mixed Inbox: one expired file + one fresh file -> expired file is
        // removed while the Inbox directory and fresh file survive.
        final mixedInbox = Directory('${tmp.path}/com.remotelink.app-Inbox')
          ..createSync();
        final staleInboxFile = _writeFile(
          '${mixedInbox.path}/old-doc.pdf',
          'old-doc',
          now.subtract(const Duration(hours: 2)),
        );
        final freshInboxFile = _writeFile(
          '${mixedInbox.path}/fresh-doc.pdf',
          'fresh-doc',
          now.subtract(const Duration(minutes: 15)),
        );

        // Stale-only Inbox: all files expired -> files and now-empty Inbox dir
        // are both removed.
        final staleInbox = Directory('${tmp.path}/com.old.bundle-Inbox')
          ..createSync();
        final ancientInboxFile = _writeFile(
          '${staleInbox.path}/ancient.zip',
          'ancient',
          now.subtract(const Duration(hours: 5)),
        );

        // Unrelated files in tmp/ must never be touched regardless of age.
        final veryOld = now.subtract(const Duration(days: 7));
        final unrelated = _writeFile('${tmp.path}/other.tmp', 'keep', veryOld);
        final identity =
            _writeFile('${tmp.path}/identity.key', 'keep-id', veryOld);
        final trust =
            _writeFile('${tmp.path}/trusted.json', 'keep-trust', veryOld);
        final settings =
            _writeFile('${tmp.path}/settings.json', 'keep-settings', veryOld);

        final report = await TransferJanitor.sweepPickerTemp(
          tmp,
          const Duration(hours: 1),
          clock.now(),
        );

        expect(report.removedFiles, 3);
        expect(report.removedDirectories, 1);
        expect(staleImage.existsSync(), isFalse);
        expect(staleInboxFile.existsSync(), isFalse);
        expect(ancientInboxFile.existsSync(), isFalse);
        expect(staleInbox.existsSync(), isFalse);

        expect(boundaryImage.existsSync(), isTrue);
        expect(freshImage.existsSync(), isTrue);
        expect(mixedInbox.existsSync(), isTrue);
        expect(freshInboxFile.existsSync(), isTrue);

        expect(unrelated.existsSync(), isTrue);
        expect(identity.existsSync(), isTrue);
        expect(trust.existsSync(), isTrue);
        expect(settings.existsSync(), isTrue);
      },
    );

    test('does not follow symlinks in picker temp directory', () async {
      final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 15, 0));
      final old = clock.now().subtract(const Duration(hours: 4));

      final outside = Directory('${sandbox.path}/outside')..createSync();
      final outsideFile = _writeFile('${outside.path}/keep.txt', 'safe', old);

      final tmp = Directory('${sandbox.path}/tmp')..createSync();
      await Link('${tmp.path}/image_picker_link.jpg').create(outsideFile.path);
      await Link('${tmp.path}/com.evil-Inbox').create(outside.path);

      final report = await TransferJanitor.sweepPickerTemp(
        tmp,
        const Duration(hours: 1),
        clock.now(),
      );

      expect(report, TransferJanitorReport.empty);
      expect(outsideFile.existsSync(), isTrue);
    });
  });
}

File _writeFile(String path, String contents, DateTime modified) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(contents);
  file.setLastModifiedSync(modified);
  return file;
}

String _manifestJson({
  required String transferId,
  required int fileCount,
}) =>
    jsonEncode(<String, Object?>{
      'version': 1,
      'namespace': 'peer-1',
      'transferId': transferId,
      'files': <Object?>[
        for (var i = 0; i < fileCount; i++)
          <String, Object?>{
            'fileId': 'file-$i',
            'fileName': 'file-$i.bin',
            'size': 128,
            'sha256': null,
            'ranges': const <Object?>[],
          },
      ],
    });
