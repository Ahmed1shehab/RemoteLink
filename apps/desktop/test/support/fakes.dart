import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remotelink_desktop/src/app/providers.dart';
import 'package:remotelink_desktop/src/domain/command_dispatcher.dart';
import 'package:remotelink_desktop/src/domain/desktop_service.dart';
import 'package:remotelink_desktop/src/domain/transfer_model.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_crypto/rl_crypto.dart';
import 'package:rl_native/rl_native.dart';
import 'package:rl_protocol/rl_protocol.dart';
import 'package:rl_transport/rl_transport.dart';

/// Fake diagnostics snapshot for widget testing.
const fakeDiagnostics = DiagnosticsInfo(
  serviceStatus: DesktopStatus(
    isRunning: true,
    deviceName: 'Test computer',
    boundPort: 41234,
    localAddresses: <String>['192.168.1.100', '10.0.0.5'],
    deviceId: 'test-device-id',
  ),
  dispatcherCounters: DispatcherCounters(
    applied: 128,
    denied: 7,
    unsupported: 3,
  ),
  backends: BackendAvailability(
    input: BackendDiagnostic(
      name: 'Input injection',
      isAvailable: false,
      unavailableReason:
          'Remote Link needs Accessibility permission. Enable it in System Settings.',
    ),
    clipboard: BackendDiagnostic(
      name: 'Clipboard sync',
      isAvailable: true,
      unavailableReason: null,
    ),
    media: BackendDiagnostic(
      name: 'Media control',
      isAvailable: false,
      unavailableReason: 'Media control is not supported on this platform',
    ),
  ),
  beacon: DiscoveryBeaconDiagnostic(
    isAdvertising: true,
    interfaces: <String>['en0', 'lo0'],
    lastError: null,
  ),
  devices: <DeviceDiagnostic>[
    DeviceDiagnostic(
      id: 'test-phone-1',
      name: 'Pixel 8 Pro',
      address: '192.168.1.50',
      tier: PermissionTier.standard,
      roundTripMillis: 12.5,
      qualityBars: 4,
    ),
  ],
);

/// Fake memory log sink pre-populated with test log records.
MemoryLogSink createFakeMemoryLogSink() {
  final sink = MemoryLogSink();
  sink.write(
    LogRecord(
      level: LogLevel.info,
      scope: 'desktop.service',
      message: 'desktop service started',
      time: DateTime(2026, 8, 16, 12, 0, 0),
      fields: const <String, Object?>{'port': 41234},
    ),
  );
  sink.write(
    LogRecord(
      level: LogLevel.debug,
      scope: 'desktop.dispatcher',
      message: 'dispatching MouseMove',
      time: DateTime(2026, 8, 16, 12, 0, 1),
    ),
  );
  sink.write(
    LogRecord(
      level: LogLevel.warn,
      scope: 'desktop.service',
      message: 'rate limit warning',
      time: DateTime(2026, 8, 16, 12, 0, 2),
    ),
  );
  sink.write(
    LogRecord(
      level: LogLevel.error,
      scope: 'native.input',
      message: 'permission missing error',
      time: DateTime(2026, 8, 16, 12, 0, 3),
    ),
  );
  return sink;
}

final fakeMemoryLogSink = createFakeMemoryLogSink();

/// [desktopHomeOverrides] plus a live clipboard history.
///
/// The history is injected rather than faked so a test drives the real ring
/// buffer: the panel's behaviour *is* the ring's behaviour, and a stub list
/// would check the widget against a model that cannot evict.
List<Override> desktopHomeOverridesWith({
  ClipboardHistory? clipboardHistory,
  ClipboardRecopy? recopy,
}) =>
    <Override>[
      ...desktopHomeOverrides,
      if (clipboardHistory != null)
        clipboardHistoryProvider.overrideWith((ref) async => clipboardHistory),
      if (recopy != null) clipboardRecopyProvider.overrideWithValue(recopy),
    ];

/// Fake file launcher for widget testing without external processes.
final class FakeFileLauncher implements FileLauncherService {
  final List<String> opened = <String>[];
  final List<String> revealed = <String>[];
  bool openResult = true;
  bool revealResult = true;

  void reset() {
    opened.clear();
    revealed.clear();
    openResult = true;
    revealResult = true;
  }

  @override
  Future<bool> openFile(String path) async {
    opened.add(path);
    return openResult;
  }

  @override
  Future<bool> revealFile(String path) async {
    revealed.add(path);
    return revealResult;
  }
}

final fakeFileLauncher = FakeFileLauncher();

/// An inert service for tests that pump the real app shell.
///
/// The root widget owns the tray and may read the service when a menu action
/// fires. Supplying every backend here ensures that even an incidental read
/// cannot construct a native backend or bind a socket in a widget test.
Future<DesktopService> createFakeDesktopService() async => DesktopService(
      identity: await DeviceIdentity.generate(),
      trustStore: InMemoryTrustStore(),
      deviceName: 'Test computer',
      appVersion: 'test',
      clock: FakeClock(),
      input: const UnsupportedInputBackend('test'),
      clipboardBackend: const UnsupportedClipboardBackend(),
      media: const UnsupportedMediaBackend(),
      brightness: const UnsupportedBrightnessBackend('test'),
      systemInfo: const UnsupportedSystemInfoBackend('test'),
      networkAdapters: const UnsupportedNetworkAdapterBackend('test'),
      screenCapture: const UnsupportedScreenCaptureBackend('test'),
    );

/// Safe provider state for rendering the desktop home screen in widget tests.
///
/// These overrides deliberately stop at the UI-facing providers. In
/// particular, they never construct [DesktopService], whose constructor loads
/// native backends and whose startup opens real network services — and they
/// hold the clipboard history in memory, so no test touches the encrypted
/// history file.
final List<Override> desktopHomeOverrides = <Override>[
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
    (ref) => Stream<List<ConnectedDevice>>.value(const <ConnectedDevice>[]),
  ),
  inputAvailabilityProvider.overrideWith(
    (ref) => Stream<({bool available, BackendFailure? reason})>.value(
      (available: true, reason: null),
    ),
  ),
  // Available, so the advisory banner stays out of the way of tests that are
  // about something else. The banner has its own test.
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
    (ref) => Stream<List<TransferRecord>>.value(const <TransferRecord>[]),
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
  startupTransferSweepProvider.overrideWithValue(
    () async => TransferJanitorReport.empty,
  ),
];

/// Helper to create a [CommandDispatcher] for testing.
CommandDispatcher createTestDispatcher({
  InputBackend? input,
  PlatformKind platform = PlatformKind.macos,
  void Function(PowerCommand)? onPowerCommand,
  void Function(LaunchApplication)? onLaunchApplication,
  void Function(OpenUrl)? onOpenUrl,
  void Function(RunCommand)? onRunCommand,
  void Function(ClipboardUpdate)? onClipboardUpdate,
  void Function(ClipboardSyncToggle)? onClipboardSyncToggle,
  void Function(MediaCommand)? onMediaCommand,
  void Function(VolumeCommand)? onVolumeCommand,
  void Function(BrightnessCommand)? onBrightnessCommand,
  void Function(DeviceRename)? onDeviceRename,
  void Function(Message)? onFileTransferMessage,
  void Function(PermissionRequest)? onPermissionRequest,
  void Function(ScreenStreamStart)? onScreenStreamStart,
  void Function(ScreenStreamStop)? onScreenStreamStop,
  void Function(ScreenConfigure)? onScreenConfigure,
}) =>
    CommandDispatcher(
      input: input ?? const UnsupportedInputBackend('test'),
      platform: platform,
      onPowerCommand: onPowerCommand ?? (_) {},
      onLaunchApplication: onLaunchApplication ?? (_) {},
      onOpenUrl: onOpenUrl ?? (_) {},
      onRunCommand: onRunCommand ?? (_) {},
      onClipboardUpdate: onClipboardUpdate ?? (_) {},
      onClipboardSyncToggle: onClipboardSyncToggle ?? (_) {},
      onMediaCommand: onMediaCommand ?? (_) {},
      onVolumeCommand: onVolumeCommand ?? (_) {},
      onBrightnessCommand: onBrightnessCommand ?? (_) {},
      onDeviceRename: onDeviceRename ?? (_) {},
      onFileTransferMessage: onFileTransferMessage ?? (_) {},
      onPermissionRequest: onPermissionRequest ?? (_) {},
      onScreenStreamStart: onScreenStreamStart ?? (_) {},
      onScreenStreamStop: onScreenStreamStop ?? (_) {},
      onScreenConfigure: onScreenConfigure ?? (_) {},
    );
