import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:remotelink_desktop/src/domain/desktop_service.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_crypto/rl_crypto.dart';
import 'package:rl_native/rl_native.dart';
import 'package:rl_protocol/rl_protocol.dart';
import 'package:rl_transport/rl_transport.dart';

final class RecordingShellBackend implements ShellBackend {
  final List<String> arguments = <String>[];

  @override
  Future<void> openUrl(String url) async {
    arguments.add(url);
  }

  @override
  Future<void> launchApplication(String identifier) async {
    arguments.add(identifier);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
      ({
        DesktopService service,
        ServerSession session,
        RecordingShellBackend shell,
      })> buildService() async {
    final phoneIdentity = await DeviceIdentity.generate();
    final desktopIdentity = await DeviceIdentity.generate();
    final trustStore = InMemoryTrustStore();
    await trustStore.upsert(
      TrustedPeer(
        id: phoneIdentity.id,
        publicKey: phoneIdentity.publicKey,
        name: 'Pixel 9 Pro',
        platform: PlatformKind.android,
        pairedAt: DateTime.now(),
        permissionTier: PermissionTier.extended.wireValue,
      ),
    );

    final server = RemoteLinkServer(
      identity: desktopIdentity,
      capabilities: const Capabilities(Capabilities.launchApps),
      trustStore: trustStore,
      clock: SystemClock(),
      port: 0,
    );
    await server.start();
    final client = RemoteLinkClient(
      identity: phoneIdentity,
      capabilities: const Capabilities(Capabilities.launchApps),
      clock: SystemClock(),
    );
    unawaited(
      client.connect(
        ConnectionTarget(
          host: '127.0.0.1',
          port: server.boundPort,
          serverPublicKey: desktopIdentity.publicKey,
        ),
      ),
    );
    final session = await server.accepted.first;

    final shell = RecordingShellBackend();
    final service = DesktopService(
      identity: await DeviceIdentity.generate(),
      trustStore: trustStore,
      deviceName: 'Test Computer',
      appVersion: '0.1.0',
      clock: SystemClock(),
      shell: shell,
      input: const UnsupportedInputBackend('test'),
      clipboardBackend: const UnsupportedClipboardBackend(),
      media: const UnsupportedMediaBackend(),
      brightness: const UnsupportedBrightnessBackend('test'),
      systemInfo: const UnsupportedSystemInfoBackend('test'),
      networkAdapters: const UnsupportedNetworkAdapterBackend('test'),
    );
    await service.registerSessionForTesting(session);
    addTearDown(() async {
      await client.disconnect();
      await server.stop();
      await service.stop();
      await trustStore.dispose();
    });

    return (service: service, session: session, shell: shell);
  }

  test(
    'a URL containing & arrives at the shell as a single argument',
    () async {
      final context = await buildService();

      await context.service.handleMessageForTesting(
        context.session,
        const OpenUrl('https://a.b/?x=1&calc'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(context.shell.arguments, <String>['https://a.b/?x=1&calc']);
    },
  );

  test('an app identifier arrives at the shell as a single argument', () async {
    final context = await buildService();

    await context.service.handleMessageForTesting(
      context.session,
      const LaunchApplication(identifier: 'a&calc.exe'),
    );
    await Future<void>.delayed(Duration.zero);

    expect(context.shell.arguments, <String>['a&calc.exe']);
  });
}
