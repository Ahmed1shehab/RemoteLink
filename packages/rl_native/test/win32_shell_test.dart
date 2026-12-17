import 'package:rl_native/src/windows/win32_shell.dart';
import 'package:test/test.dart';

void main() {
  test('a URL with & reaches ShellExecuteW as a single target', () async {
    final recorded = <(String, String)>[];
    final backend = Win32ShellBackend(
      runner: (operation, target) async {
        recorded.add((operation, target));
      },
    );

    await backend.openUrl('https://a.b/?x=1&calc');

    expect(recorded, <(String, String)>[('open', 'https://a.b/?x=1&calc')]);
  });

  test('a launch target with shell metacharacters stays one target', () async {
    final recorded = <(String, String)>[];
    final backend = Win32ShellBackend(
      runner: (operation, target) async {
        recorded.add((operation, target));
      },
    );

    await backend.launchApplication(r'C:\Apps\a&calc.exe');

    expect(recorded, <(String, String)>[('open', r'C:\Apps\a&calc.exe')]);
  });
}
