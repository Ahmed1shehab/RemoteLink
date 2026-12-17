import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rl_core/rl_core.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'src/app/brand.dart';
import 'src/app/crash_capture.dart';
import 'src/app/l10n.dart';
import 'src/app/providers.dart';
import 'src/app/theme.dart';
import 'src/domain/auto_start.dart';
import 'src/domain/desktop_preferences.dart';
import 'src/ui/home_screen.dart';

/// Entry point for the desktop companion.
///
/// The product is a background service, not a window. The window is an
/// occasional inspector the user opens to pair a phone or check status, and the
/// service must keep running when it closes — which is why `setPreventClose`
/// is set and the close button hides rather than exits.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final memorySink = MemoryLogSink();
  final directory = await desktopAppDirectory();
  final fileSink = FileLogSink(
    path: '${directory.path}/remotelink.log',
  );

  Log.level = kReleaseBuild ? LogLevel.info : LogLevel.debug;
  Log.sink = MultiLogSink(<LogSink>[
    const ConsoleLogSink(),
    memorySink,
    fileSink,
  ]);

  final crashHandler = CrashHandler(
    memorySink: memorySink,
    sink: fileSink,
  );
  CrashHandler.instance = crashHandler;
  installCrashCapture(crashHandler);

  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: Size(1040, 720),
      minimumSize: Size(720, 540),
      center: true,
      title: kProductName,
      titleBarStyle: TitleBarStyle.normal,
    ),
    () async {
      // Started by the login item: register everything and stay out of the way.
      // The tray icon is the only thing the user should see until they ask for
      // more.
      if (!_startedMinimised) await windowManager.show();

      // Intercepting close is what makes this a service rather than an app: the
      // listener hides the window and leaves the socket, discovery beacon, and
      // clipboard watcher running.
      await windowManager.setPreventClose(true);
    },
  );

  await _configureAutoLaunch();

  runApp(
    ProviderScope(
      overrides: <Override>[
        memoryLogSinkProvider.overrideWithValue(memorySink),
        fileLogSinkProvider.overrideWithValue(fileSink),
        crashHandlerProvider.overrideWithValue(crashHandler),
      ],
      child: const RemoteLinkDesktopApp(),
    ),
  );
}

/// Set by the build system for release binaries.
const bool kReleaseBuild = bool.fromEnvironment('dart.vm.product');

/// Starting minimised is the point: the user installed a service, and a window
/// appearing at every login is the thing that makes people disable autostart.
Future<void> _configureAutoLaunch() async {
  final directory = await desktopAppDirectory();
  final preferences =
      DesktopPreferences.open(File('${directory.path}/settings.json'));
  final autoStart = AutoStart(
    label: kAutoStartLabel,
    executablePath: Platform.resolvedExecutable,
  );
  await reconcileAutoStart(
    preferences: preferences,
    enable: autoStart.enable,
    disable: autoStart.disable,
  );
}

/// True when launched by the login item rather than by the user.
///
/// The window is suppressed in that case: a service that opens a window on
/// every boot is a service people uninstall.
bool get _startedMinimised =>
    Platform.executableArguments.contains(AutoStart.minimisedFlag) ||
    // `flutter run` does not forward arguments, so the same flag is honoured
    // from the environment for testing the boot path.
    Platform.environment['REMOTELINK_MINIMISED'] == '1';

class RemoteLinkDesktopApp extends StatelessWidget {
  const RemoteLinkDesktopApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: kProductName,
        debugShowCheckedModeBanner: false,
        theme: remoteLinkTheme(Brightness.light),
        darkTheme: remoteLinkTheme(Brightness.dark),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const _TrayHost(child: HomeScreen()),
      );
}

/// Owns the menu-bar item and the window's close behaviour.
///
/// These belong together because they are two halves of one decision. The app
/// is a background service: `setPreventClose(true)` stops the red button from
/// quitting it, and `LSUIElement` keeps it out of the Dock. Each is right on
/// its own and together they are a trap — without a menu-bar icon and a close
/// handler, the window cannot be dismissed *or* reopened, and the service runs
/// on with no way to reach it.
///
/// So the tray icon is not decoration here. It is the only affordance the user
/// has while the window is hidden, which is almost all of the time.
class _TrayHost extends ConsumerStatefulWidget {
  const _TrayHost({required this.child});

  final Widget child;

  @override
  ConsumerState<_TrayHost> createState() => _TrayHostState();
}

class _TrayHostState extends ConsumerState<_TrayHost> with WindowListener {
  late final TrayController _tray;
  int _lastCount = -1;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);

    _tray = TrayController(
      onShowWindow: () async {
        await windowManager.show();
        await windowManager.focus();
      },
      onQuit: () async {
        // Tear the service down before the process exits so the discovery
        // beacon sends its goodbye and clients drop the entry immediately
        // instead of waiting for it to time out.
        final service = ref.read(desktopServiceProvider).valueOrNull;
        await service?.stop();
        await _tray.dispose();
        await windowManager.destroy();
      },
      onTogglePairing: ({required bool enabled}) {
        final service = ref.read(desktopServiceProvider).valueOrNull;
        if (service != null) service.acceptsNewPairings = enabled;
      },
    );

    unawaited(_tray.initialise(connectedCount: 0));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_runStartupJanitor());
    });
  }

  Future<void> _runStartupJanitor() async {
    try {
      final report = await ref.read(startupTransferSweepProvider)();
      if (!report.isEmpty) {
        Log.scoped('desktop.transfer.janitor').info(
          'swept stale transfer storage',
          fields: <String, Object?>{
            'removedDirectories': report.removedDirectories,
            'removedFiles': report.removedFiles,
            'reclaimedBytes': report.reclaimedBytes,
          },
        );
      }
    } on Object catch (error) {
      Log.scoped('desktop.transfer.janitor').debug(
        () => 'startup transfer sweep skipped: $error',
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(_tray.rebuild(
      connectedCount: _lastCount == -1 ? 0 : _lastCount,
      l10n: context.l10n,
    ));
  }

  /// The red button hides rather than quits — that is what makes this a
  /// service. Without this handler `setPreventClose(true)` leaves a button that
  /// simply does nothing when clicked.
  @override
  void onWindowClose() {
    Log.scoped('desktop.window').info('close intercepted');
    unawaited(windowManager.hide());
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    unawaited(_tray.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(connectedDevicesProvider).valueOrNull?.length ?? 0;

    // Rebuilt only when the count actually changes. The provider emits on every
    // device update, and rewriting the native menu on each one would be a
    // visible flicker in the menu bar.
    if (count != _lastCount) {
      _lastCount = count;
      unawaited(_tray.rebuild(
        connectedCount: count,
        l10n: context.l10n,
      ));
    }

    return widget.child;
  }
}

/// Owns the tray icon and its menu.
///
/// Kept as a plain class rather than a widget because the tray outlives every
/// window: it is the only interface the user has while the app is hidden, which
/// is most of the time.
class TrayController with TrayListener {
  TrayController({
    required this.onShowWindow,
    required this.onQuit,
    required this.onTogglePairing,
  });

  final VoidCallback onShowWindow;
  final VoidCallback onQuit;
  final void Function({required bool enabled}) onTogglePairing;

  static const String _keyShow = 'show';
  static const String _keyPairing = 'pairing';
  static const String _keyQuit = 'quit';

  bool _pairingEnabled = true;

  Future<void> initialise({
    required int connectedCount,
    AppLocalizations? l10n,
  }) async {
    final loc = l10n ?? currentAppLocalizations();
    await trayManager.setIcon(
      Platform.isWindows ? 'assets/tray/icon.ico' : 'assets/tray/icon.png',
      // macOS renders template images in the menu bar's own colour, so the
      // icon inverts correctly in dark mode instead of staying black.
      isTemplate: Platform.isMacOS,
    );
    await trayManager.setToolTip(kProductName);
    await rebuild(connectedCount: connectedCount, l10n: loc);
    trayManager.addListener(this);
  }

  /// Rebuilds the menu so it reflects live state.
  Future<void> rebuild({
    required int connectedCount,
    AppLocalizations? l10n,
  }) async {
    final loc = l10n ?? currentAppLocalizations();
    await trayManager.setContextMenu(
      Menu(
        items: <MenuItem>[
          MenuItem(
            label: loc.connectedStatusLabel(connectedCount),
            disabled: true,
          ),
          MenuItem.separator(),
          MenuItem(key: _keyShow, label: loc.openProduct(kProductName)),
          MenuItem.checkbox(
            key: _keyPairing,
            label: loc.allowNewDevicesToPair,
            checked: _pairingEnabled,
          ),
          MenuItem.separator(),
          MenuItem(key: _keyQuit, label: loc.quitProduct(kProductName)),
        ],
      ),
    );
  }

  @override
  void onTrayIconMouseDown() {
    // Left click opens the window on Windows, where that is the convention.
    // macOS shows the menu on any click, matching every other status item.
    if (Platform.isWindows) {
      onShowWindow();
    } else {
      unawaited(trayManager.popUpContextMenu());
    }
  }

  @override
  void onTrayIconRightMouseDown() {
    if (Platform.isWindows) {
      unawaited(trayManager.popUpContextMenu());
    } else {
      onShowWindow();
    }
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case _keyShow:
        onShowWindow();
      case _keyPairing:
        _pairingEnabled = !_pairingEnabled;
        onTogglePairing(enabled: _pairingEnabled);
      case _keyQuit:
        onQuit();
    }
  }

  Future<void> dispose() async {
    trayManager.removeListener(this);
    await trayManager.destroy();
  }
}
