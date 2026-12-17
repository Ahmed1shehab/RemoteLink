import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remotelink_mobile/main.dart';
import 'package:remotelink_mobile/src/app/providers.dart';
import 'package:remotelink_mobile/src/features/devices/auto_connect.dart';
import 'package:remotelink_mobile/src/features/devices/link_service.dart';
import 'package:remotelink_mobile/src/features/devices/remember_prompt.dart';
import 'package:remotelink_mobile/src/features/host/host_providers.dart';
import 'package:remotelink_mobile/src/features/host/phone_host_service.dart';
import 'package:remotelink_mobile/src/features/premium/premium_providers.dart';
import 'package:remotelink_mobile/src/features/share/share_intake.dart';
import 'package:remotelink_mobile/src/features/transfer/transfer_controller.dart';
import 'package:remotelink_mobile/src/features/watch/watch_bridge.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_transport/rl_transport.dart';

import 'support/fakes.dart';

void main() {
  List<Override> mobileAppOverrides(List<Override> extra) => <Override>[
        ...mobileDeviceListOverrides(discoveryOperational: true),
        connectionRetargetProvider.overrideWith((ref) {}),
        backgroundLinkProvider.overrideWith((ref) {}),
        watchBridgeProvider.overrideWith((ref) {}),
        phoneHostRunnerProvider.overrideWith((ref) {}),
        rememberNegotiationProvider.overrideWith((ref) {}),
        desktopRenameProvider.overrideWith((ref) async {}),
        interstitialCoordinatorProvider.overrideWith((ref) {}),
        shareIntakeProvider.overrideWithValue(const InertShareIntake()),
        clientStateProvider.overrideWith(
          (ref) => Stream<ClientState>.value(ClientState.idle),
        ),
        inboundPairingsProvider.overrideWith(
          (ref) => Stream<List<PendingInboundPairing>>.value(
            const <PendingInboundPairing>[],
          ),
        ),
        inboundConnectionsProvider.overrideWith(
          (ref) => Stream<List<PendingInboundConnection>>.value(
            const <PendingInboundConnection>[],
          ),
        ),
        inboundRememberProvider.overrideWith(
          (ref) => Stream<List<PendingInboundRemember>>.value(
            const <PendingInboundRemember>[],
          ),
        ),
        transferControllerProvider.overrideWith(
          (ref) => _InertTransferController(),
        ),
        ...extra,
      ];

  testWidgets('runs startup sweep once after the first frame without blocking',
      (tester) async {
    final sweepStarted = Completer<void>();
    final releaseSweep = Completer<TransferJanitorReport>();
    var sweepCalls = 0;

    final container = ProviderContainer(
      overrides: mobileAppOverrides(<Override>[
        startupTransferSweepProvider.overrideWithValue(() {
          sweepCalls++;
          if (!sweepStarted.isCompleted) sweepStarted.complete();
          return releaseSweep.future;
        }),
      ]),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: RemoteLinkApp(),
        ),
      ),
    );

    // First frame completed even though the sweep future has not settled yet.
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(sweepStarted.isCompleted, isTrue);
    expect(sweepCalls, 1);

    // Trigger a root rebuild via ThemeModeNotifier — sweep must not run again.
    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.light);
    await tester.pump();
    await tester.pump();
    expect(sweepCalls, 1);

    releaseSweep.complete(TransferJanitorReport.empty);
    await tester.pump();
    expect(sweepCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sweeps mobile transfer partials and iOS picker temp copies on launch '
    'without touching identity, trust store, settings, or kept files',
    (tester) async {
      late Directory sandbox;
      late Directory transferRoot;
      late Directory pickerTemp;
      late Directory emptyDir;
      late Directory expiredDir;
      late Directory freshDir;
      late File strayTmp;
      late File stalePickerImage;
      late File freshPickerImage;
      late File staleInboxFile;
      late File freshInboxFile;
      late File unrelatedTemp;
      late File keptMedia;
      late File identityFile;
      late File trustFile;
      late File settingsFile;

      final clock = FakeClock(start: DateTime.utc(2026, 12, 17, 14, 0));
      final now = clock.now();

      await tester.runAsync(() async {
        sandbox = await Directory.systemTemp.createTemp('mobile_janitor_test_');
        transferRoot = Directory('${sandbox.path}/incoming')..createSync();
        pickerTemp = Directory('${sandbox.path}/ios_tmp')..createSync();

        final partials = Directory(
          '${transferRoot.path}/${TransferJanitor.partialsDirectoryName}',
        )..createSync();

        final veryOld = now.subtract(const Duration(days: 14));
        identityFile = _writeFile(
          '${transferRoot.path}/remotelink.identity.private',
          'key',
          veryOld,
        );
        trustFile = _writeFile(
          '${transferRoot.path}/remotelink.trust.peers',
          '[]',
          veryOld,
        );
        settingsFile = _writeFile(
          '${transferRoot.path}/remotelink.settings.pointer',
          '{}',
          veryOld,
        );
        keptMedia = _writeFile(
          '${transferRoot.path}/received/photo.jpg',
          'kept',
          veryOld,
        );

        emptyDir = Directory('${partials.path}/t-empty')..createSync();

        expiredDir = Directory('${partials.path}/t-expired')..createSync();
        final expiredAt = now.subtract(const Duration(hours: 25));
        _writeFile(
          '${expiredDir.path}/manifest.json',
          _manifestJson('t-expired'),
          expiredAt,
        );
        _writeFile('${expiredDir.path}/old.part', 'stale', expiredAt);

        freshDir = Directory('${partials.path}/t-fresh')..createSync();
        final freshAt = now.subtract(const Duration(hours: 1));
        _writeFile(
          '${freshDir.path}/manifest.json',
          _manifestJson('t-fresh'),
          freshAt,
        );
        _writeFile('${freshDir.path}/live.part', 'fresh', freshAt);
        strayTmp = _writeFile(
          '${freshDir.path}/manifest.json.tmp-55555',
          'tmp',
          freshAt,
        );

        stalePickerImage = _writeFile(
          '${pickerTemp.path}/image_picker_OLD.jpg',
          'old-img',
          now.subtract(const Duration(hours: 2)),
        );
        freshPickerImage = _writeFile(
          '${pickerTemp.path}/image_picker_NEW.jpg',
          'new-img',
          now.subtract(const Duration(minutes: 15)),
        );
        staleInboxFile = _writeFile(
          '${pickerTemp.path}/com.remotelink.app-Inbox/old.pdf',
          'old-pdf',
          now.subtract(const Duration(hours: 2)),
        );
        freshInboxFile = _writeFile(
          '${pickerTemp.path}/com.remotelink.app-Inbox/fresh.pdf',
          'fresh-pdf',
          now.subtract(const Duration(minutes: 10)),
        );
        unrelatedTemp = _writeFile(
          '${pickerTemp.path}/keep.tmp',
          'unrelated',
          veryOld,
        );
      });
      addTearDown(() async {
        await tester.runAsync(() async {
          if (sandbox.existsSync()) await sandbox.delete(recursive: true);
        });
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: mobileAppOverrides(<Override>[
            clockProvider.overrideWithValue(clock),
            mobileTransferDirectoryProvider
                .overrideWith((ref) async => transferRoot),
            pickerTempDirectoryProvider.overrideWithValue(pickerTemp),
          ]),
          child: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: RemoteLinkApp(),
          ),
        ),
      );

      for (var i = 0;
          i < 200 &&
              (emptyDir.existsSync() ||
                  expiredDir.existsSync() ||
                  strayTmp.existsSync() ||
                  stalePickerImage.existsSync() ||
                  staleInboxFile.existsSync());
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
      expect(File('${freshDir.path}/live.part').existsSync(), isTrue);

      expect(stalePickerImage.existsSync(), isFalse);
      expect(staleInboxFile.existsSync(), isFalse);
      expect(freshPickerImage.existsSync(), isTrue);
      expect(freshInboxFile.existsSync(), isTrue);
      expect(unrelatedTemp.existsSync(), isTrue);

      expect(keptMedia.existsSync(), isTrue);
      expect(identityFile.existsSync(), isTrue);
      expect(trustFile.existsSync(), isTrue);
      expect(settingsFile.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failing startup sweep never crashes launch', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mobileAppOverrides(<Override>[
          startupTransferSweepProvider.overrideWithValue(
            () async => throw const FileSystemException('permission denied'),
          ),
        ]),
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: RemoteLinkApp(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

final class _InertTransferController extends StateNotifier<TransferState>
    implements MobileTransferController {
  _InertTransferController() : super(const TransferState());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
