import 'package:meta/meta.dart';
import 'package:rl_protocol/rl_protocol.dart' as proto;

import 'json_util.dart';

/// Maximum steps a sequence action may contain.
const int maxSequenceSteps = 8;

/// Maximum delay between two sequence steps, in milliseconds.
const int maxSequenceDelayMs = 2000;

/// A control's behaviour, expressed as data.
///
/// Actions compile to existing protocol messages; there is no remote-specific
/// wire message. A remote is just a presentation over actions the desktop
/// already understands.
@immutable
sealed class RemoteAction {
  const RemoteAction();

  factory RemoteAction.fromJson(Object? json, {String path = 'action'}) =>
      parseRemoteAction(json, path: path);
}

/// A key chord such as `primary+t` or `shift+arrowLeft`.
///
/// `primary` is resolved by the compiler: Command on macOS, Control elsewhere.
final class RemoteKeyChordAction extends RemoteAction {
  const RemoteKeyChordAction(this.keys);

  final List<String> keys;
}

/// A named shortcut resolved by the desktop's keymap.
final class RemoteShortcutAction extends RemoteAction {
  const RemoteShortcutAction(this.shortcut);

  final proto.NamedShortcut shortcut;
}

/// Direct Unicode text injection.
final class RemoteTextAction extends RemoteAction {
  const RemoteTextAction(this.text);

  final String text;
}

/// A media transport command.
final class RemoteMediaAction extends RemoteAction {
  const RemoteMediaAction({
    required this.action,
    this.seekSeconds = 10,
    this.preferKeySimulation = false,
  });

  final proto.MediaAction action;
  final int seekSeconds;
  final bool preferKeySimulation;
}

/// A system volume change.
final class RemoteVolumeAction extends RemoteAction {
  const RemoteVolumeAction({required this.mode, this.value = 0});

  final proto.VolumeMode mode;
  final double value;
}

/// A mouse button click.
final class RemoteMouseAction extends RemoteAction {
  const RemoteMouseAction({
    this.button = proto.MouseButton.left,
    this.clickCount = 1,
  });

  final proto.MouseButton button;
  final int clickCount;
}

/// A wheel or trackpad scroll.
final class RemoteScrollAction extends RemoteAction {
  const RemoteScrollAction({
    this.linesX = 0,
    this.linesY = 0,
    this.pixelsX = 0,
    this.pixelsY = 0,
    this.isMomentum = false,
    this.isPrecise = true,
  });

  final int linesX;
  final int linesY;
  final int pixelsX;
  final int pixelsY;
  final bool isMomentum;
  final bool isPrecise;
}

/// Launches an application by desktop-indexed identifier.
final class RemoteLaunchAction extends RemoteAction {
  const RemoteLaunchAction({
    required this.identifier,
    this.arguments = const <String>[],
  });

  final String identifier;
  final List<String> arguments;
}

/// Opens a URL; `{param}` is replaced by the caller's prompt value.
final class RemoteUrlAction extends RemoteAction {
  const RemoteUrlAction(this.template);

  final String template;
}

/// A step inside a sequence. [delayMs] is the wait before this step runs.
@immutable
final class RemoteSequenceStep {
  const RemoteSequenceStep({required this.action, this.delayMs = 0})
      : assert(delayMs >= 0 && delayMs <= maxSequenceDelayMs);

  final RemoteAction action;
  final int delayMs;
}

/// Runs up to [maxSequenceSteps] actions in order with bounded delays.
final class RemoteSequenceAction extends RemoteAction {
  const RemoteSequenceAction(this.steps);

  final List<RemoteSequenceStep> steps;
}

/// Parses one action object from a remote definition.
RemoteAction parseRemoteAction(Object? json, {String path = 'action'}) {
  final map = readObject(json, path);
  final type = normaliseToken(readString(map['type'], '$path.type'));

  switch (type) {
    case 'key':
    case 'keychord':
    case 'chord':
    case 'keys':
      return _parseKeyChord(map, path);
    case 'shortcut':
      return RemoteShortcutAction(_parseShortcut(map, path));
    case 'text':
      return RemoteTextAction(
        readString(map['text'] ?? map['value'], '$path.text'),
      );
    case 'media':
      return _parseMedia(map, path);
    case 'volume':
      return _parseVolume(map, path);
    case 'mouse':
      return _parseMouse(map, path);
    case 'scroll':
      return _parseScroll(map, path);
    case 'launch':
      return _parseLaunch(map, path);
    case 'url':
      return _parseUrl(map, path);
    case 'sequence':
      return _parseSequence(map, path);
    default:
      throw FormatException('$path.type: unknown action type "$type"');
  }
}

RemoteKeyChordAction _parseKeyChord(Map<String, Object?> map, String path) {
  final rawKeys = map['keys'];
  final List<String> rawTokens;
  if (rawKeys != null) {
    rawTokens = readStringList(rawKeys, '$path.keys', allowEmpty: false);
  } else {
    final chord = readString(
      map['chord'] ?? map['key'],
      '$path.chord',
    );
    rawTokens = <String>[chord];
  }

  final tokens = <String>[
    for (final raw in rawTokens)
      for (final piece in raw.split('+'))
        if (piece.trim().isNotEmpty) piece.trim(),
  ];
  if (tokens.isEmpty) {
    throw FormatException('$path.keys must not be empty');
  }
  return RemoteKeyChordAction(List<String>.unmodifiable(tokens));
}

proto.NamedShortcut _parseShortcut(Map<String, Object?> map, String path) {
  final raw = readString(
    map['name'] ?? map['shortcut'],
    '$path.name',
  );
  final wanted = normaliseToken(raw);
  for (final shortcut in proto.NamedShortcut.values) {
    if (shortcut == proto.NamedShortcut.unrecognised) continue;
    if (normaliseToken(shortcut.name) == wanted) return shortcut;
  }
  throw FormatException('$path.name: unknown shortcut "$raw"');
}

RemoteMediaAction _parseMedia(Map<String, Object?> map, String path) {
  final raw = readString(map['action'] ?? map['command'], '$path.action');
  final wanted = normaliseToken(raw);
  proto.MediaAction? action;
  for (final candidate in proto.MediaAction.values) {
    if (normaliseToken(candidate.name) == wanted) {
      action = candidate;
      break;
    }
  }
  if (action == null) {
    throw FormatException('$path.action: unknown media action "$raw"');
  }
  return RemoteMediaAction(
    action: action,
    seekSeconds: readInt(map['seekSeconds'], '$path.seekSeconds', fallback: 10),
    preferKeySimulation: readBool(
      map['preferKeySimulation'],
      '$path.preferKeySimulation',
      fallback: false,
    ),
  );
}

RemoteVolumeAction _parseVolume(Map<String, Object?> map, String path) {
  final raw = readString(map['mode'], '$path.mode');
  final wanted = normaliseToken(raw);
  proto.VolumeMode? mode;
  for (final candidate in proto.VolumeMode.values) {
    if (normaliseToken(candidate.name) == wanted) {
      mode = candidate;
      break;
    }
  }
  if (mode == null) {
    throw FormatException('$path.mode: unknown volume mode "$raw"');
  }
  return RemoteVolumeAction(
    mode: mode,
    value: readDouble(map['value'], '$path.value', fallback: 0),
  );
}

RemoteMouseAction _parseMouse(Map<String, Object?> map, String path) {
  final raw = readOptionalString(map['button'], '$path.button');
  var button = proto.MouseButton.left;
  if (raw != null) {
    final wanted = normaliseToken(raw);
    proto.MouseButton? found;
    for (final candidate in proto.MouseButton.values) {
      if (normaliseToken(candidate.name) == wanted) {
        found = candidate;
        break;
      }
    }
    if (found == null) {
      throw FormatException('$path.button: unknown mouse button "$raw"');
    }
    button = found;
  }
  return RemoteMouseAction(
    button: button,
    clickCount: readIntInRange(
      map['clickCount'],
      '$path.clickCount',
      fallback: 1,
      min: 1,
      max: 3,
    ),
  );
}

RemoteScrollAction _parseScroll(Map<String, Object?> map, String path) {
  return RemoteScrollAction(
    linesX: readInt(map['linesX'], '$path.linesX', fallback: 0),
    linesY: readInt(map['linesY'], '$path.linesY', fallback: 0),
    pixelsX: readInt(map['pixelsX'], '$path.pixelsX', fallback: 0),
    pixelsY: readInt(map['pixelsY'], '$path.pixelsY', fallback: 0),
    isMomentum: readBool(
      map['isMomentum'],
      '$path.isMomentum',
      fallback: false,
    ),
    isPrecise: readBool(map['isPrecise'], '$path.isPrecise', fallback: true),
  );
}

RemoteLaunchAction _parseLaunch(Map<String, Object?> map, String path) {
  final identifier = readString(
    map['identifier'] ?? map['app'],
    '$path.identifier',
  );
  final rawArguments = map['arguments'];
  final arguments = rawArguments == null
      ? const <String>[]
      : readStringList(rawArguments, '$path.arguments');
  return RemoteLaunchAction(
    identifier: identifier,
    arguments: arguments,
  );
}

RemoteUrlAction _parseUrl(Map<String, Object?> map, String path) {
  return RemoteUrlAction(
    readString(map['url'] ?? map['template'], '$path.url'),
  );
}

RemoteSequenceAction _parseSequence(Map<String, Object?> map, String path) {
  final rawSteps = readList(map['steps'], '$path.steps');
  if (rawSteps.isEmpty) {
    throw FormatException('$path.steps must not be empty');
  }
  if (rawSteps.length > maxSequenceSteps) {
    throw FormatException(
      '$path.steps has ${rawSteps.length} steps; max is $maxSequenceSteps',
    );
  }

  final steps = <RemoteSequenceStep>[];
  for (var i = 0; i < rawSteps.length; i++) {
    final stepPath = '$path.steps[$i]';
    final object = readObject(rawSteps[i], stepPath);
    final actionValue = object['action'];
    final Object actionJson =
        actionValue is Map<String, Object?> ? actionValue : object;
    final action = parseRemoteAction(actionJson, path: '$stepPath.action');
    if (action is RemoteSequenceAction) {
      throw FormatException('$stepPath: nested sequences are not allowed');
    }
    final delay = readIntInRange(
      object['delayMs'] ?? object['delay'],
      '$stepPath.delayMs',
      fallback: 0,
      min: 0,
      max: maxSequenceDelayMs,
    );
    steps.add(RemoteSequenceStep(action: action, delayMs: delay));
  }
  return RemoteSequenceAction(List<RemoteSequenceStep>.unmodifiable(steps));
}
