import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:rl_core/rl_core.dart';

import '../shell_backend.dart';
import 'win32_ffi.dart';

/// Runs one shell-open request. [target] is passed as one string: the URL or
/// application identifier exactly as the phone sent it.
typedef ShellExecuteRunner = Future<void> Function(
    String operation, String target);

/// Calls `ShellExecuteW` with [target] as `lpFile`.
///
/// `lpFile` is a single wide string, never a command line, so `&`, `|` and
/// other shell metacharacters cannot start another program. Returns the raw
/// `HINSTANCE`: a value greater than 32 means success, 32 or less an error.
int shellExecuteOpen(
  String operation,
  String target, {
  String? parameters,
  String? directory,
  int showCommand = SW_SHOWNORMAL,
}) {
  final operationPtr = operation.toNativeUtf16();
  final targetPtr = target.toNativeUtf16();
  final parametersPtr = parameters?.toNativeUtf16() ?? nullptr;
  final directoryPtr = directory?.toNativeUtf16() ?? nullptr;
  try {
    return _bindings.shellExecuteW(
      0,
      operationPtr,
      targetPtr,
      parametersPtr,
      directoryPtr,
      showCommand,
    );
  } finally {
    calloc.free(operationPtr);
    calloc.free(targetPtr);
    if (parametersPtr != nullptr) calloc.free(parametersPtr);
    if (directoryPtr != nullptr) calloc.free(directoryPtr);
  }
}

/// Lazily constructed so this file can be imported on platforms without
/// `shell32.dll`.
final Win32Bindings _bindings = Win32Bindings();

/// Windows implementation of [ShellBackend] backed by `ShellExecuteW`.
final class Win32ShellBackend implements ShellBackend {
  Win32ShellBackend({ShellExecuteRunner? runner}) : _runner = runner;

  final ShellExecuteRunner? _runner;
  final Log _log = Log.scoped('native.shell.win32');

  @override
  Future<void> openUrl(String url) => _run('open', url);

  @override
  Future<void> launchApplication(String identifier) => _run('open', identifier);

  Future<void> _run(String operation, String target) async {
    final runner = _runner;
    if (runner != null) {
      await runner(operation, target);
      return;
    }
    final result = shellExecuteOpen(operation, target);
    if (result <= 32) {
      _log.warn(
        'ShellExecuteW failed',
        fields: <String, Object?>{'result': result},
      );
    }
  }
}
