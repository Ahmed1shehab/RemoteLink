/// Opens URLs and launches applications through the operating system's own
/// shell, without a command interpreter in between.
abstract interface class ShellBackend {
  Future<void> openUrl(String url);

  Future<void> launchApplication(String identifier);
}

/// A [ShellBackend] for platforms with no shell integration wired up.
final class UnsupportedShellBackend implements ShellBackend {
  const UnsupportedShellBackend();

  @override
  Future<void> openUrl(String url) async {}

  @override
  Future<void> launchApplication(String identifier) async {}
}
