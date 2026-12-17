import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_crypto/rl_crypto.dart';
import 'package:rl_native/rl_native.dart';
import 'package:rl_protocol/rl_protocol.dart';
import 'package:rl_transport/rl_transport.dart';

import '../domain/auto_start.dart';
import '../domain/clipboard_history_store.dart';
import '../domain/command_registry.dart';
import '../domain/desktop_preferences.dart';
import '../domain/desktop_service.dart';
import '../domain/file_launcher.dart';
import '../domain/file_transfer_store.dart';
import '../domain/instance_lock.dart';
import '../domain/transfer_model.dart';
import 'l10n.dart';

/// Riverpod, not Bloc.
///
/// The decision is recorded in `docs/adr/0002-state-management.md`; the short
/// version is that this app is mostly *streams of derived state* — connected
/// devices, latency, clipboard status, pairing requests — rather than a set of
/// complex state machines. Riverpod expresses that with a provider per stream
/// and compile-checked dependency injection, where Bloc would need an event
/// class, a state class, and a mapper for each one. The state machines that do
/// exist (handshake, reconnection) live in `rl_transport` as plain Dart and are
/// tested without any state-management library at all.

/// Where identity, trust, and settings are stored.
final appDirectoryProvider =
    FutureProvider<Directory>((ref) => desktopAppDirectory());

/// The same directory, reachable before there is a [ProviderScope].
///
/// `main` has to settle the login item before the first frame — a service that
/// waits for someone to open a settings screen before deciding whether it
/// starts at login has already missed the only moment that matters. It is the
/// literal `RemoteLink` and not the product's new spelling because it is a path
/// on disk: renaming it would leave every existing installation's identity key,
/// trust store and clipboard history behind in a folder nothing reads.
Future<Directory> desktopAppDirectory() async {
  final base = await getApplicationSupportDirectory();
  final directory = Directory('${base.path}/RemoteLink');
  if (!directory.existsSync()) {
    await directory.create(recursive: true);
  }
  return directory;
}

/// The user's own choices about the app: start at login, and whatever follows.
final desktopPreferencesProvider =
    FutureProvider<DesktopPreferences>((ref) async {
  final directory = await ref.watch(appDirectoryProvider.future);
  return DesktopPreferences.open(File('${directory.path}/settings.json'));
});

/// The login-item registration, as one object the UI and tests share.
///
/// A provider rather than a constructor call inside the notifier so a widget
/// test can exercise the switch without registering a real login item on the
/// machine running the suite.
final autoStartProvider = Provider<AutoStart>(
  (ref) => AutoStart(
    label: kAutoStartLabel,
    executablePath: Platform.resolvedExecutable,
  ),
);

/// Seam for opening files in their default application and revealing them in the
/// desktop operating system's file manager.
///
/// Abstracted behind an interface and provider so widget tests can exercise
/// transfer completion and user file-opening actions without spawning child
/// processes or depending on host window managers.
abstract interface class FileLauncherService {
  Future<bool> openFile(String path);
  Future<bool> revealFile(String path);
}

final class SystemFileLauncher implements FileLauncherService {
  const SystemFileLauncher();

  @override
  Future<bool> openFile(String path) => FileLauncher.openFile(path);

  @override
  Future<bool> revealFile(String path) => FileLauncher.revealFile(path);
}

/// The active file launcher implementation used by desktop UI components.
final fileLauncherProvider = Provider<FileLauncherService>(
  (ref) => const SystemFileLauncher(),
);

/// Whether the companion is registered to start when the user logs in.
///
/// The state is the user's stored answer rather than a live reading of the
/// login item, and the two are reconciled at launch. Reading the OS on every
/// build would be a `launchctl` call or a registry query per frame, and would
/// also make the switch flick back on its own if a managed device quietly
/// refused the registration — which is a thing to report, not to model as the
/// user having changed their mind.
final startAtLoginProvider =
    StateNotifierProvider<StartAtLoginNotifier, bool>(StartAtLoginNotifier.new);

final class StartAtLoginNotifier extends StateNotifier<bool> {
  StartAtLoginNotifier(this._ref) : super(true) {
    unawaited(_load());
  }

  final Ref _ref;

  Future<void> _load() async {
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    if (!mounted) return;
    state = preferences.boolean(PreferenceKeys.startAtLogin, orElse: true);
  }

  Future<void> set({required bool enabled}) async {
    // Optimistic, so the switch moves under the finger rather than after a
    // round trip to `launchctl`.
    state = enabled;
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    await preferences.setBoolean(
      PreferenceKeys.startAtLogin,
      value: enabled,
    );
    final autoStart = _ref.read(autoStartProvider);
    if (enabled) {
      await autoStart.enable();
    } else {
      await autoStart.disable();
    }
  }
}

/// This computer's long-term identity, generated once and reused forever.
///
/// The private key currently lives in a file with owner-only permissions. That
/// is honest but not final: the OS keystores — DPAPI on Windows, Keychain on
/// macOS — are the correct home for it and are tracked as the first hardening
/// task after milestone 1. The threat this leaves open is an attacker who
/// already has read access to the user's profile, who at that point has larger
/// opportunities than impersonating a remote-control server.
final identityProvider = FutureProvider<DeviceIdentity>((ref) async {
  final directory = await ref.watch(appDirectoryProvider.future);
  final keyFile = File('${directory.path}/identity.key');

  if (keyFile.existsSync()) {
    final bytes = await keyFile.readAsBytes();
    return DeviceIdentity.fromPrivateKey(bytes);
  }

  final identity = await DeviceIdentity.generate();
  final privateKey = await identity.extractPrivateKey();
  await keyFile.writeAsBytes(privateKey, flush: true);

  // Owner-only. Best effort: the call is a no-op on filesystems without POSIX
  // permissions, which is why the keystore migration matters.
  if (!Platform.isWindows) {
    await Process.run('chmod', <String>['600', keyFile.path]);
  }

  Log.scoped('desktop.identity').info(
    'generated a new device identity',
    fields: <String, Object?>{'id': identity.id.value},
  );
  return identity;
});

/// Paired devices, persisted to disk.
final trustStoreProvider = FutureProvider<TrustStore>((ref) async {
  final directory = await ref.watch(appDirectoryProvider.future);
  final store = FileTrustStore(File('${directory.path}/trusted.json'));
  await store.load();
  ref.onDispose(store.dispose);
  return store;
});

/// The name shown to phones. Defaults to the machine's hostname.
final deviceNameProvider =
    StateProvider<String>((ref) => Platform.localHostname);

/// Injectable clock, so tests can drive timing without waiting.
final clockProvider = Provider<Clock>((ref) => SystemClock());

/// Where this computer keeps Downloads, or the app's own directory if it has
/// none.
///
/// Resolved rather than stored, so a Downloads folder the user moves is
/// followed instead of leaving the app pointing at where it used to be.
Future<Directory> _defaultDestination(Ref ref) async {
  final downloads = await getDownloadsDirectory();
  final Directory base =
      downloads ?? await ref.watch(appDirectoryProvider.future);
  return Directory('${base.path}/RemoteLink');
}

/// The folder incoming files are saved into.
///
/// The stored choice when there is one, and this machine's Downloads folder
/// when there is not.
final downloadDirectoryProvider = FutureProvider<Directory>((ref) async {
  final preferences = await ref.watch(desktopPreferencesProvider.future);
  final chosen = preferences.string(PreferenceKeys.downloadDirectory);
  if (chosen != null) return Directory(chosen);
  return _defaultDestination(ref);
});

final incomingTransferStoreProvider =
    FutureProvider<IncomingTransferStore>((ref) async {
  final destination = await ref.watch(downloadDirectoryProvider.future);
  return FileTransferStore(destination);
});

/// Startup transfer storage sweep function, injectable for tests.
typedef StartupTransferSweep = Future<TransferJanitorReport> Function();

/// Sweeps stale partial transfers under the desktop download directory.
///
/// Resolved through a provider so tests can verify startup scheduling without
/// touching host OS folders.
final startupTransferSweepProvider = Provider<StartupTransferSweep>((ref) {
  final clock = ref.watch(clockProvider);
  return () async {
    final root = await ref.read(downloadDirectoryProvider.future);
    return TransferJanitor.sweep(
      root,
      TransferJanitor.defaultMaxAge,
      clock.now(),
    );
  };
});

/// Changes where incoming files are saved.
///
/// Writes the store's destination in place rather than invalidating the
/// provider. The service is built from that provider, so rebuilding it would
/// close the listening socket and drop every connected phone — which is not a
/// reasonable thing to do because someone picked a different folder.
final class DownloadDirectoryController {
  DownloadDirectoryController(this._ref);

  final Ref _ref;

  /// Points future transfers at [directory].
  Future<void> choose(Directory directory) async {
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    await preferences.setString(
      PreferenceKeys.downloadDirectory,
      directory.path,
    );
    _applyToStore(directory);
  }

  /// Goes back to this machine's Downloads folder.
  Future<void> reset() async {
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    await preferences.remove(PreferenceKeys.downloadDirectory);
    _applyToStore(await _defaultDestination(_ref));
  }

  void _applyToStore(Directory directory) {
    final store = _ref.read(incomingTransferStoreProvider).valueOrNull;
    if (store is FileTransferStore) store.destination = directory;
    // The provider is refreshed only so screens reading it redraw. It is
    // already resolved, so this does not rebuild the service.
    _ref.invalidate(downloadDirectoryProvider);
  }
}

final downloadDirectoryControllerProvider =
    Provider<DownloadDirectoryController>(DownloadDirectoryController.new);

/// The last few things copied on this computer.
///
/// Owned here rather than inside [DesktopService] because it outlives the
/// service: stopping and restarting the listener must not empty the list the
/// user is looking at. The service writes to it, the window reads from it, and
/// both hold the same instance.
///
/// Startup restores from disk only if the encrypted file is there — which is
/// what "the user opted in" looks like. A first run, or a run after the user
/// turned persistence off, finds nothing and stays memory-only.
final clipboardHistoryProvider = FutureProvider<ClipboardHistory>((ref) async {
  final history = ClipboardHistory(clock: ref.watch(clockProvider));
  ref.onDispose(() => unawaited(history.dispose()));

  final directory = await ref.watch(appDirectoryProvider.future);
  final restored = await history.restore(
    EncryptedFileClipboardHistoryStore.inDirectory(directory),
  );
  if (restored) {
    Log.scoped('desktop.clipboard.history').info(
      'restored the clipboard history from encrypted storage',
      fields: <String, Object?>{'entries': history.entries.length},
    );
  }
  return history;
});

/// The history as the window renders it.
///
/// Separate from [clipboardHistoryProvider] for the same reason
/// [desktopStatusProvider] is separate from [desktopServiceProvider]: passive
/// rendering should not require the object that touches the filesystem.
final clipboardHistoryViewProvider =
    StreamProvider<ClipboardHistorySnapshot>((ref) async* {
  final history = await ref.watch(clipboardHistoryProvider.future);
  yield history.snapshot;
  yield* history.changes;
});

/// Puts a history entry back on this computer's clipboard.
///
/// A function behind a provider rather than a direct reach into
/// [desktopServiceProvider], so the history panel can be exercised in a widget
/// test without constructing the native-backed service.
typedef ClipboardRecopy = Future<bool> Function(ClipboardHistoryEntry entry);

final clipboardRecopyProvider = Provider<ClipboardRecopy>(
  (ref) => (entry) async {
    final service = await ref.read(desktopServiceProvider.future);
    return service.clipboard.recopy(entry);
  },
);

/// Turns opt-in persistence on or off.
///
/// Takes its collaborators rather than a `Ref` so it reads the same from a
/// widget and from a test, and so the one security-relevant decision here —
/// which directory the ciphertext lands in — is visible at the call site.
///
/// Off deletes the ciphertext *and* its key, so "off" means there is nothing
/// left on disk rather than a file nobody is reading.
Future<void> setClipboardHistoryPersistence({
  required ClipboardHistory history,
  required Directory directory,
  required bool enabled,
}) async {
  if (!enabled) {
    await history.disablePersistence();
    return;
  }
  await history.enablePersistence(
    EncryptedFileClipboardHistoryStore.inDirectory(directory),
  );
}

/// A separate MAC key derived from the identity secret already held on disk.
final commandRegistryProvider = FutureProvider<CommandRegistry>((ref) async {
  final directory = await ref.watch(appDirectoryProvider.future);
  final identity = await ref.watch(identityProvider.future);
  final privateKey = await identity.extractPrivateKey();
  try {
    final macKey = await Primitives.hkdf(
      secret: privateKey,
      salt: const [],
      info: 'command-registry:v1',
    );
    try {
      final registry =
          await CommandRegistry.open(directory: directory, secret: macKey);
      ref.onDispose(registry.dispose);
      return registry;
    } finally {
      Primitives.wipe(macKey);
    }
  } finally {
    Primitives.wipe(privateKey);
  }
});

/// The running service.
final desktopServiceProvider = FutureProvider<DesktopService>((ref) async {
  final identity = await ref.watch(identityProvider.future);
  final trustStore = await ref.watch(trustStoreProvider.future);
  // A name edit must not recreate the server and disconnect every phone.
  // Settings updates the running service through announceOwnName instead.
  final name = ref.read(deviceNameProvider);
  final transferStore = await ref.watch(incomingTransferStoreProvider.future);
  final directory = await ref.watch(appDirectoryProvider.future);
  final history = await ref.watch(clipboardHistoryProvider.future);
  final registry = await ref.watch(commandRegistryProvider.future);

  final preferences = await ref.watch(desktopPreferencesProvider.future);

  final service = DesktopService(
    identity: identity,
    trustStore: trustStore,
    deviceName: name,
    appVersion: '0.1.0',
    clock: ref.watch(clockProvider),
    instanceLock: InstanceLock(File('${directory.path}/instance.lock')),
    incomingTransferStore: transferStore,
    peerClipboardSettingsFile: File('${directory.path}/clipboard_peers.json'),
    clipboardHistory: history,
    commandRegistry: registry,
  )
    // Before `start`, not after. The server reads this when it binds, and a
    // phone that reconnects in the moment between the two would be let in
    // without anyone being asked — rare, and exactly the case the setting is
    // switched on for.
    ..asksBeforeConnecting = preferences.boolean(
      PreferenceKeys.askBeforeConnecting,
      orElse: true,
    );

  await service.start();
  // Settings can change the name while startup is still binding sockets.
  // In that window the UI has no service value to announce through yet.
  final currentName = ref.read(deviceNameProvider);
  if (service.deviceName != currentName) {
    await service.announceOwnName(currentName);
  }
  ref.onDispose(service.stop);
  return service;
});

/// The service state rendered by the home screen.
///
/// Keeping this projection separate from [desktopServiceProvider] lets the UI
/// be exercised without constructing the native-backed service. Commands still
/// reach the service when the user invokes them, while passive rendering only
/// depends on these inert values.
final desktopStatusProvider = FutureProvider<DesktopStatus>((ref) async {
  final name = ref.watch(deviceNameProvider);
  final service = await ref.watch(desktopServiceProvider.future);
  return DesktopStatus(
    isRunning: service.isRunning,
    deviceName: name,
    boundPort: service.boundPort,
    localAddresses: service.localAddresses,
    deviceId: service.identity.id.value,
  );
});

/// Render-only state exposed by [desktopStatusProvider].
final class DesktopStatus {
  const DesktopStatus({
    required this.isRunning,
    required this.deviceName,
    required this.boundPort,
    required this.localAddresses,
    required this.deviceId,
  });

  final bool isRunning;
  final String deviceName;
  final int boundPort;
  final List<String> localAddresses;
  final String deviceId;
}

/// Connected devices, live.
final connectedDevicesProvider =
    StreamProvider<List<ConnectedDevice>>((ref) async* {
  final service = await ref.watch(desktopServiceProvider.future);

  // The current snapshot is emitted before the change stream. `deviceChanges`
  // only fires when something *changes*, so without this the provider sits in
  // its loading state forever on a quiet network — and the UI shows a spinner
  // caption instead of the empty state that explains what to do next.
  yield service.devices;
  yield* service.deviceChanges;
});

/// Whether a paired device is asked about each time it connects.
///
/// Stored, and pushed at the live service as well as at the next launch — see
/// [DesktopService.asksBeforeConnecting]. The notifier holds the user's answer
/// rather than reading the service, so the switch is still right before the
/// service has finished starting.
final askBeforeConnectingProvider =
    StateNotifierProvider<AskBeforeConnectingNotifier, bool>(
  AskBeforeConnectingNotifier.new,
);

final class AskBeforeConnectingNotifier extends StateNotifier<bool> {
  AskBeforeConnectingNotifier(this._ref) : super(true) {
    unawaited(_load());
  }

  final Ref _ref;

  Future<void> _load() async {
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    if (!mounted) return;
    state = preferences.boolean(
      PreferenceKeys.askBeforeConnecting,
      orElse: true,
    );
  }

  Future<void> set({required bool enabled}) async {
    state = enabled;
    final preferences = await _ref.read(desktopPreferencesProvider.future);
    await preferences.setBoolean(
      PreferenceKeys.askBeforeConnecting,
      value: enabled,
    );
    final service = _ref.read(desktopServiceProvider).valueOrNull;
    if (service != null) service.asksBeforeConnecting = enabled;
  }
}

/// Trusted devices held at the door, waiting on the user.
final connectionRequestProvider = StreamProvider<PendingConnection>((ref) {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) return const Stream<PendingConnection>.empty();
  return service.connectionRequests;
});

/// Connected devices this computer could be told to stop asking about.
final rememberRequestProvider = StreamProvider<PendingRemember>((ref) {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) return const Stream<PendingRemember>.empty();
  return service.rememberRequests;
});

/// Pairing requests waiting on the user.
final pairingRequestProvider = StreamProvider<PendingPairing>((ref) {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) return const Stream<PendingPairing>.empty();
  return service.pairingRequests;
});

/// Permission elevation requests waiting on the user.
final permissionRequestProvider =
    StreamProvider<PendingPermissionRequest>((ref) {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) return const Stream<PendingPermissionRequest>.empty();
  return service.permissionRequests;
});

/// Incoming file transfer requests awaiting explicit user approval.
final incomingTransferRequestProvider =
    StreamProvider<PendingIncomingTransfer>((ref) {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) return const Stream<PendingIncomingTransfer>.empty();
  return service.incomingTransferRequests;
});

/// Active and recent transfers on desktop.
final transfersProvider = StreamProvider<List<TransferRecord>>((ref) async* {
  final service = ref.watch(desktopServiceProvider).valueOrNull;
  if (service == null) {
    yield const <TransferRecord>[];
    return;
  }
  yield service.transfers;
  yield* service.transferChanges;
});

/// Every paired device, connected or not.
final trustedPeersProvider = FutureProvider<List<TrustedPeer>>((ref) async {
  final store = await ref.watch(trustStoreProvider.future);
  return store.listPeers();
});

/// Devices both ends agreed to remember, by device id.
///
/// A stream rather than a future because the set changes while the window is
/// open — an agreement settles the moment the other device answers — and a
/// switch that shows the state at the time the page was built is a switch that
/// lies within seconds of an agreement being made.
final rememberedPeersProvider = StreamProvider<Set<String>>((ref) async* {
  final store = await ref.watch(trustStoreProvider.future);

  Future<Set<String>> read() async => <String>{
        for (final peer in await store.listPeers())
          if (peer.autoAdmit) peer.id.value,
      };

  yield await read();
  await for (final _ in store.changes) {
    yield await read();
  }
});

/// Whether input injection is currently possible.
///
/// False on macOS until Accessibility permission is granted, which is the
/// single most common reason a fresh install appears connected but does
/// nothing.
/// A [StreamProvider], not a plain [Provider].
///
/// Permission can be granted while the app is running, and a plain provider is
/// computed once and never re-evaluated — so the banner would stay up forever
/// even after the user did what it asked. That is a particularly bad failure:
/// the user follows the instructions, nothing changes, and they conclude the
/// app is broken.
/// Devices currently receiving this screen.
///
/// Emits the current set before the change stream, for the same reason
/// [connectedDevicesProvider] does: a stream that only fires on change leaves
/// the UI in its loading state until something happens, and "is anyone
/// watching my screen right now" is a question that must be answerable
/// immediately rather than after the next event.
final screenViewersProvider = StreamProvider<List<String>>((ref) async* {
  final service = await ref.watch(desktopServiceProvider.future);
  yield service.screenViewers;
  yield* service.screenViewerChanges;
});

final inputAvailabilityProvider =
    StreamProvider<({bool available, BackendFailure? reason})>((ref) async* {
  final service = await ref.watch(desktopServiceProvider.future);

  yield (
    available: service.inputAvailable,
    reason: service.inputUnavailableReason,
  );

  await for (final _ in service.inputAvailabilityChanges) {
    yield (
      available: service.inputAvailable,
      reason: service.inputUnavailableReason,
    );
  }
});

/// Whether the host can capture its screen, and why not when it cannot.
final screenCaptureAvailabilityProvider =
    StreamProvider<({bool available, BackendFailure? reason})>((ref) async* {
  final service = await ref.watch(desktopServiceProvider.future);

  yield (
    available: service.screenCaptureAvailable,
    reason: service.screenCaptureUnavailableReason,
  );

  await for (final _ in service.screenCaptureAvailabilityChanges) {
    yield (
      available: service.screenCaptureAvailable,
      reason: service.screenCaptureUnavailableReason,
    );
  }
});

/// Which platform this build is on, for UI copy that differs by OS.
final platformProvider = Provider<PlatformKind>(
  (ref) => NativeBackends.currentPlatform,
);

/// In-memory log buffer backing the diagnostics panel.
final memoryLogSinkProvider = Provider<MemoryLogSink>((ref) {
  final sink = Log.sink;
  if (sink is MemoryLogSink) return sink;
  if (sink is MultiLogSink) {
    for (final s in sink.sinks) {
      if (s is MemoryLogSink) return s;
    }
  }
  return MemoryLogSink();
});

/// File log sink backing persistent on-disk diagnostics.
final fileLogSinkProvider = Provider<FileLogSink?>((ref) {
  final sink = Log.sink;
  if (sink is FileLogSink) return sink;
  if (sink is MultiLogSink) {
    for (final s in sink.sinks) {
      if (s is FileLogSink) return s;
    }
  }
  return null;
});

/// Crash handler capturing uncaught exceptions alongside recent logs.
final crashHandlerProvider = Provider<CrashHandler>((ref) {
  return CrashHandler.instance ??
      CrashHandler(
        memorySink: ref.watch(memoryLogSinkProvider),
        sink: ref.watch(fileLogSinkProvider),
      );
});

/// Projects a live connection into what the diagnostics screen renders.
///
/// A named function rather than an expression inside the provider so that it
/// can be tested against a real [ConnectedDevice]. A widget test that overrides
/// the whole provider proves the *screen* draws what it is handed and says
/// nothing at all about whether anything hands it the right thing — which is
/// where a field quietly stops being populated.
@visibleForTesting
DeviceDiagnostic deviceDiagnosticFor(ConnectedDevice device) =>
    DeviceDiagnostic(
      id: device.id.value,
      name: device.name,
      address: device.address,
      tier: device.tier,
      roundTripMillis: device.quality.roundTripMillis,
      qualityBars: device.quality.bars,
      awaitingPairing: device.awaitingPairing,
      clipboardSyncEnabled: device.clipboardSyncEnabled,
      phoneControlBlocked: phoneControlBlockedReason(device),
    );

/// Diagnostic snapshot provider for the diagnostics panel.
///
/// Keeping this projection separate from [desktopServiceProvider] lets the UI
/// be exercised without constructing the native-backed service.
final desktopDiagnosticsProvider =
    StreamProvider<DiagnosticsInfo>((ref) async* {
  final service = await ref.watch(desktopServiceProvider.future);

  DiagnosticsInfo buildSnapshot() => DiagnosticsInfo(
        serviceStatus: DesktopStatus(
          isRunning: service.isRunning,
          deviceName: service.deviceName,
          boundPort: service.boundPort,
          localAddresses: service.localAddresses,
          deviceId: service.identity.id.value,
        ),
        dispatcherCounters: DispatcherCounters(
          applied: service.commandAppliedCount,
          denied: service.commandDeniedCount,
          unsupported: service.commandUnsupportedCount,
        ),
        backends: BackendAvailability(
          input: BackendDiagnostic(
            name: currentAppLocalizations().backendInputName,
            isAvailable: service.inputAvailable,
            failure: service.inputUnavailableReason,
          ),
          clipboard: BackendDiagnostic(
            name: currentAppLocalizations().backendClipboardName,
            isAvailable: service.clipboardAvailable,
            failure: service.clipboardUnavailableReason,
          ),
          media: BackendDiagnostic(
            name: currentAppLocalizations().backendMediaName,
            isAvailable: service.mediaAvailable,
            failure: service.mediaUnavailableReason,
          ),
        ),
        beacon: DiscoveryBeaconDiagnostic(
          isAdvertising: service.isDiscoveryAdvertising,
          interfaces: service.discoveryInterfaces,
          lastError: service.discoveryLastError,
        ),
        devices: <DeviceDiagnostic>[
          for (final device in service.devices) deviceDiagnosticFor(device),
        ],
      );

  yield buildSnapshot();

  final controller = StreamController<void>();
  final sub1 = service.deviceChanges.listen((_) => controller.add(null));
  final sub2 =
      service.inputAvailabilityChanges.listen((_) => controller.add(null));
  final timer =
      Timer.periodic(const Duration(seconds: 1), (_) => controller.add(null));

  ref.onDispose(() {
    sub1.cancel();
    sub2.cancel();
    timer.cancel();
    controller.close();
  });

  await for (final _ in controller.stream) {
    yield buildSnapshot();
  }
});

/// Discovery beacon status reported on the desktop diagnostics panel.
final class DiscoveryBeaconDiagnostic {
  const DiscoveryBeaconDiagnostic({
    required this.isAdvertising,
    required this.interfaces,
    this.lastError,
  });

  /// Whether the beacon is actively broadcasting UDP announcements or Bonjour records.
  final bool isAdvertising;

  /// Interface names on which discovery is currently bound/active.
  final List<String> interfaces;

  /// Most recent error encountered during discovery socket binding or advertising, if any.
  final String? lastError;
}

/// Diagnostic snapshot data structure.
final class DiagnosticsInfo {
  const DiagnosticsInfo({
    required this.serviceStatus,
    required this.dispatcherCounters,
    required this.backends,
    required this.devices,
    this.beacon = const DiscoveryBeaconDiagnostic(
      isAdvertising: false,
      interfaces: <String>[],
    ),
  });

  final DesktopStatus serviceStatus;
  final DispatcherCounters dispatcherCounters;
  final BackendAvailability backends;
  final List<DeviceDiagnostic> devices;
  final DiscoveryBeaconDiagnostic beacon;
}

/// Statistics from [CommandDispatcher].
final class DispatcherCounters {
  const DispatcherCounters({
    required this.applied,
    required this.denied,
    required this.unsupported,
  });

  final int applied;
  final int denied;
  final int unsupported;
}

/// Status and optional unavailable reason for a single native backend.
final class BackendDiagnostic {
  const BackendDiagnostic({
    required this.name,
    required this.isAvailable,
    this.unavailableReason,
    this.failure,
  });

  final String name;
  final bool isAvailable;
  final String? unavailableReason;
  final BackendFailure? failure;
}

/// Availability of all platform backends.
final class BackendAvailability {
  const BackendAvailability({
    required this.input,
    required this.clipboard,
    required this.media,
  });

  final BackendDiagnostic input;
  final BackendDiagnostic clipboard;
  final BackendDiagnostic media;
}

/// Diagnostic view of a connected peer device.
final class DeviceDiagnostic {
  const DeviceDiagnostic({
    required this.id,
    required this.name,
    required this.address,
    required this.tier,
    required this.roundTripMillis,
    required this.qualityBars,
    this.awaitingPairing = false,
    this.clipboardSyncEnabled = true,
    this.phoneControlBlocked,
  });

  final String id;
  final String name;
  final String address;
  final PermissionTier tier;
  final double roundTripMillis;
  final int qualityBars;
  final bool awaitingPairing;
  final bool clipboardSyncEnabled;

  /// Why this computer cannot drive this phone, or `null` if it can.
  ///
  /// Carried on the diagnostics view rather than shown on the home screen. It
  /// is a standing fact about the pair rather than an action, and it is true of
  /// every device today — a line of explanation on every tile of the main
  /// screen would be permanent clutter for a feature that does not exist. The
  /// diagnostics screen is where someone goes to ask why something is missing.
  final PhoneControlBlock? phoneControlBlocked;
}
