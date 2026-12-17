import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remotelink_desktop/main.dart';
import 'package:remotelink_desktop/src/app/providers.dart';
import 'package:remotelink_desktop/src/domain/desktop_service.dart';
import 'package:remotelink_desktop/src/domain/transfer_model.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_transport/rl_transport.dart';

import 'support/fakes.dart';

void main() {
  const trayChannel = MethodChannel('tray_manager');
  const windowChannel = MethodChannel('window_manager');

  setUp(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(trayChannel, (_) async => null);
    messenger.setMockMethodCallHandler(windowChannel, (_) async => null);
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(trayChannel, null);
    messenger.setMockMethodCallHandler(windowChannel, null);
  });

  testWidgets('runs startup sweep once after the first frame without blocking',
      (tester) async {
    final sweepStarted = Completer<void>();
    final releaseSweep = Completer<TransferJanitorReport>();
    final devicesController =
        StreamController<List<ConnectedDevice>>.broadcast();
    addTearDown(devicesController.close);

    var sweepCalls = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...desktopHomeOverrides,
          desktopServiceProvider
              .overrideWith((ref) => createFakeDesktopService()),
          connectedDevicesProvider
              .overrideWith((ref) => devicesController.stream),
          startupTransferSweepProvider.overrideWithValue(() {
            sweepCalls++;
            if (!sweepStarted.isCompleted) sweepStarted.complete();
            return releaseSweep.future;
          }),
        ],
        child: const RemoteLinkDesktopApp(),
      ),
    );

    // First frame completed even though the sweep future is still pending —
    // startup is never blocked on disk I/O.
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(sweepStarted.isCompleted, isTrue);
    expect(sweepCalls, 1);

    // Rebuilding the root host (e.g. device list updates) never re-runs it.
    devicesController.add(const <ConnectedDevice>[]);
    await tester.pump();
    await tester.pump();
    expect(sweepCalls, 1);

    releaseSweep.complete(TransferJanitorReport.empty);
    await tester.pump();
    expect(sweepCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'startup sweep cleans desktop transfer root and leaves state alone',
      (tester) async {
    late Directory sandbox;
    late Directory downloadRoot;
    late Directory emptyDir;
    late Directory expiredDir;
    late Directory freshDir;
    late File strayTmp;
    late File identityFile;
    late File trustFile;
    late File settingsFile;
    late File downloadedFile;

    final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 14, 0));
    final now = clock.now();

    await tester.runAsync(() async {
      sandbox = await Directory.systemTemp.createTemp('desktop_janitor_test_');
      downloadRoot = Directory('${sandbox.path}/RemoteLink')..createSync();
      final partials = Directory(
        '${downloadRoot.path}/${TransferJanitor.partialsDirectoryName}',
      )..createSync();

      final old = now.subtract(const Duration(days: 10));
      identityFile = _writeFile('${downloadRoot.path}/identity.key', 'id', old);
      trustFile = _writeFile('${downloadRoot.path}/trusted.json', '{}', old);
      settingsFile =
          _writeFile('${downloadRoot.path}/settings.json', '{}', old);
      downloadedFile =
          _writeFile('${downloadRoot.path}/invoice.pdf', 'pdf', old);

      emptyDir = Directory('${partials.path}/empty')..createSync();

      expiredDir = Directory('${partials.path}/expired')..createSync();
      final expiredAt = now.subtract(const Duration(hours: 25));
      _writeFile(
        '${expiredDir.path}/manifest.json',
        _manifestJson('expired'),
        expiredAt,
      );
      _writeFile('${expiredDir.path}/a.part', 'stale', expiredAt);

      freshDir = Directory('${partials.path}/fresh')..createSync();
      final freshAt = now.subtract(const Duration(hours: 2));
      _writeFile(
        '${freshDir.path}/manifest.json',
        _manifestJson('fresh'),
        freshAt,
      );
      _writeFile('${freshDir.path}/b.part', 'active', freshAt);
      strayTmp = _writeFile(
        '${freshDir.path}/manifest.json.tmp-12345',
        'stray',
        freshAt,
      );
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        if (sandbox.existsSync()) await sandbox.delete(recursive: true);
      });
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          desktopStatusProvider.overrideWith(
            (ref) async => const DesktopStatus(
              isRunning: false,
              deviceName: 'Test computer',
              boundPort: 41234,
              localAddresses: <String>[],
              deviceId: 'test-device-id',
            ),
          ),
          connectedDevicesProvider.overrideWith(
            (ref) =>
                Stream<List<ConnectedDevice>>.value(const <ConnectedDevice>[]),
          ),
          inputAvailabilityProvider.overrideWith(
            (ref) => Stream<({bool available, BackendFailure? reason})>.value(
              (available: true, reason: null),
            ),
          ),
          screenCaptureAvailabilityProvider.overrideWith(
            (ref) => Stream<({bool available, BackendFailure? reason})>.value(
              (available: true, reason: null),
            ),
          ),
          screenViewersProvider.overrideWith(
            (ref) => Stream<List<String>>.value(const <String>[]),
          ),
          pairingRequestProvider.overrideWith(
            (ref) => const Stream<PendingPairing>.empty(),
          ),
          permissionRequestProvider.overrideWith(
            (ref) => const Stream<PendingPermissionRequest>.empty(),
          ),
          incomingTransferRequestProvider.overrideWith(
            (ref) => const Stream<PendingIncomingTransfer>.empty(),
          ),
          transfersProvider.overrideWith(
            (ref) =>
                Stream<List<TransferRecord>>.value(const <TransferRecord>[]),
          ),
          desktopDiagnosticsProvider.overrideWith(
            (ref) => Stream<DiagnosticsInfo>.value(fakeDiagnostics),
          ),
          fileLauncherProvider.overrideWithValue(fakeFileLauncher),
          memoryLogSinkProvider.overrideWithValue(fakeMemoryLogSink),
          clipboardHistoryProvider.overrideWith((ref) async {
            final history = ClipboardHistory();
            ref.onDispose(() => unawaited(history.dispose()));
            return history;
          }),
          clipboardRecopyProvider.overrideWithValue((entry) async => true),
          desktopServiceProvider
              .overrideWith((ref) => createFakeDesktopService()),
          clockProvider.overrideWithValue(clock),
          downloadDirectoryProvider.overrideWith((ref) async => downloadRoot),
        ],
        child: const RemoteLinkDesktopApp(),
      ),
    );

    for (var i = 0;
        i < 200 &&
            (emptyDir.existsSync() ||
                expiredDir.existsSync() ||
                strayTmp.existsSync());
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump();
    }

    expect(emptyDir.existsSync(), isFalse);
    expect(expiredDir.existsSync(), isFalse);
    expect(strayTmp.existsSync(), isFalse);
    expect(freshDir.existsSync(), isTrue);
    expect(File('${freshDir.path}/b.part').existsSync(), isTrue);

    expect(identityFile.existsSync(), isTrue);
    expect(trustFile.existsSync(), isTrue);
    expect(settingsFile.existsSync(), isTrue);
    expect(downloadedFile.existsSync(), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failing startup sweep never crashes launch', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...desktopHomeOverrides,
          desktopServiceProvider
              .overrideWith((ref) => createFakeDesktopService()),
          startupTransferSweepProvider.overrideWithValue(
            () async => throw const FileSystemException('permission denied'),
          ),
        ],
        child: const RemoteLinkDesktopApp(),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

File _writeFile(String path, String contents, DateTime modified) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(contents);
  file.setLastModifiedSync(modified);
  return file;
}

String _manifestJson(String transferId) => jsonEncode(<String, Object?>{
      'version': 1,
      'namespace': 'peer-1',
      'transferId': transferId,
      'files': <Object?>[
        <String, Object?>{
          'fileId': 'f-1',
          'fileName': 'file.bin',
          'size': 64,
          'sha256': null,
          'ranges': const <Object?>[],
        },
      ],
    });
