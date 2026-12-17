import 'dart:io';

import '../shell_backend.dart';

/// macOS launches through `open`, with the target as its own argv entry.
final class MacosShellBackend implements ShellBackend {
  const MacosShellBackend();

  @override
  Future<void> openUrl(String url) async {
    await Process.run('open', <String>[url]);
  }

  @override
  Future<void> launchApplication(String identifier) async {
    await Process.run('open', <String>['-a', identifier]);
  }
}
