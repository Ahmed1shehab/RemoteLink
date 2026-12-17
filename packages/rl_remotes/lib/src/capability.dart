import 'package:rl_protocol/rl_protocol.dart';

import 'json_util.dart';

/// Protocol capability a remote needs before it should be offered.
///
/// The bit values come straight from [Capabilities]; this enum only adds the
/// stable, human-readable names used in JSON assets.
enum RemoteCapability {
  mouse(Capabilities.mouse),
  keyboard(Capabilities.keyboard),
  clipboardText(Capabilities.clipboardText),
  clipboardImage(Capabilities.clipboardImage),
  clipboardFiles(Capabilities.clipboardFiles),
  screenCapture(Capabilities.screenCapture),
  mediaControl(Capabilities.mediaControl),
  mediaMetadata(Capabilities.mediaMetadata),
  fileTransfer(Capabilities.fileTransfer),
  powerControl(Capabilities.powerControl),
  launchApps(Capabilities.launchApps),
  runCommands(Capabilities.runCommands),
  gamepad(Capabilities.gamepad),
  presentation(Capabilities.presentation),
  compression(Capabilities.compression),
  unreliableChannel(Capabilities.unreliableChannel),
  sessionResumption(Capabilities.sessionResumption),
  gestures(Capabilities.gestures),
  brightness(Capabilities.brightness),
  phoneControl(Capabilities.phoneControl),
  commandRegistry(Capabilities.commandRegistry);

  const RemoteCapability(this.bit);

  final int bit;

  static RemoteCapability? tryParse(String raw) {
    final wanted = normaliseToken(raw);
    for (final capability in values) {
      if (normaliseToken(capability.name) == wanted) return capability;
    }
    return null;
  }

  static RemoteCapability parse(String raw, String path) {
    final capability = tryParse(raw);
    if (capability == null) {
      throw FormatException('$path: unknown capability "$raw"');
    }
    return capability;
  }
}
