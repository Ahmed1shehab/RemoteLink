import 'package:meta/meta.dart';

import 'action.dart';
import 'json_util.dart';
import 'localized_text.dart';

/// One widget in a remote's layout.
@immutable
sealed class RemoteControl {
  const RemoteControl({this.id, this.label});

  final String? id;
  final LocalizedText? label;

  factory RemoteControl.fromJson(Object? json, {String path = 'control'}) =>
      parseRemoteControl(json, path: path);
}

/// A single labelled button that runs [action].
final class RemoteButton extends RemoteControl {
  const RemoteButton({
    super.id,
    super.label,
    required this.action,
    this.icon,
  });

  final RemoteAction action;
  final String? icon;
}

/// Four directional arrows plus an optional centre button.
final class RemoteDpad extends RemoteControl {
  const RemoteDpad({
    super.id,
    super.label,
    required this.up,
    required this.down,
    required this.left,
    required this.right,
    this.center,
  });

  final RemoteAction up;
  final RemoteAction down;
  final RemoteAction left;
  final RemoteAction right;
  final RemoteAction? center;
}

/// A fixed-column grid of buttons, used for keypads and action tiles.
final class RemoteGrid extends RemoteControl {
  const RemoteGrid({
    super.id,
    super.label,
    required this.columns,
    required this.items,
  });

  final int columns;
  final List<RemoteButton> items;
}

/// A draggable scrolling surface. The widget sends MouseScroll directly.
final class RemoteScrollWheel extends RemoteControl {
  const RemoteScrollWheel({super.id, super.label});
}

/// A text field that either injects raw text or fills an action's `{param}`.
final class RemoteTextPrompt extends RemoteControl {
  const RemoteTextPrompt({
    super.id,
    super.label,
    this.placeholder,
    this.action,
  });

  final LocalizedText? placeholder;
  final RemoteAction? action;
}

/// A list of applications installed on the computer.
final class RemoteAppList extends RemoteControl {
  const RemoteAppList({super.id, super.label, this.placeholder});

  final LocalizedText? placeholder;
}

/// A list of running processes on the computer.
final class RemoteProcessList extends RemoteControl {
  const RemoteProcessList({super.id, super.label});
}

/// Parses one control object from a remote's layout.
RemoteControl parseRemoteControl(Object? json, {String path = 'control'}) {
  final map = readObject(json, path);
  final type = normaliseToken(readString(map['type'], '$path.type'));

  switch (type) {
    case 'button':
      return _parseButton(map, path);
    case 'dpad':
      return _parseDpad(map, path);
    case 'grid':
      return _parseGrid(map, path);
    case 'scrollwheel':
      return RemoteScrollWheel(
        id: _readId(map, path),
        label: _readLabel(map, path),
      );
    case 'textprompt':
      return _parseTextPrompt(map, path);
    case 'applist':
      return RemoteAppList(
        id: _readId(map, path),
        label: _readLabel(map, path),
        placeholder: _readOptionalLabel(map, path, 'placeholder'),
      );
    case 'processlist':
      return RemoteProcessList(
        id: _readId(map, path),
        label: _readLabel(map, path),
      );
    default:
      throw FormatException('$path.type: unknown control type "$type"');
  }
}

RemoteButton _parseButton(Map<String, Object?> map, String path) {
  final label = _readLabel(map, path);
  if (label == null) {
    throw FormatException('$path.label is required for a button');
  }
  return RemoteButton(
    id: _readId(map, path),
    label: label,
    icon: readOptionalString(map['icon'], '$path.icon'),
    action: parseRemoteAction(map['action'], path: '$path.action'),
  );
}

RemoteDpad _parseDpad(Map<String, Object?> map, String path) {
  final centerJson = map['center'];
  return RemoteDpad(
    id: _readId(map, path),
    label: _readLabel(map, path),
    up: parseRemoteAction(map['up'], path: '$path.up'),
    down: parseRemoteAction(map['down'], path: '$path.down'),
    left: parseRemoteAction(map['left'], path: '$path.left'),
    right: parseRemoteAction(map['right'], path: '$path.right'),
    center: centerJson == null
        ? null
        : parseRemoteAction(centerJson, path: '$path.center'),
  );
}

RemoteGrid _parseGrid(Map<String, Object?> map, String path) {
  final rawItems = readList(map['items'], '$path.items');
  if (rawItems.isEmpty) {
    throw FormatException('$path.items must not be empty');
  }
  final items = <RemoteButton>[];
  for (var i = 0; i < rawItems.length; i++) {
    final itemPath = '$path.items[$i]';
    final item = readObject(rawItems[i], itemPath);
    items.add(_parseButton(item, itemPath));
  }
  return RemoteGrid(
    id: _readId(map, path),
    label: _readLabel(map, path),
    columns: readIntInRange(
      map['columns'],
      '$path.columns',
      fallback: 3,
      min: 1,
      max: 12,
    ),
    items: List<RemoteButton>.unmodifiable(items),
  );
}

RemoteTextPrompt _parseTextPrompt(Map<String, Object?> map, String path) {
  final actionJson = map['action'];
  return RemoteTextPrompt(
    id: _readId(map, path),
    label: _readLabel(map, path),
    placeholder: _readOptionalLabel(map, path, 'placeholder'),
    action: actionJson == null
        ? null
        : parseRemoteAction(actionJson, path: '$path.action'),
  );
}

String? _readId(Map<String, Object?> map, String path) {
  final id = readOptionalString(map['id'], '$path.id');
  if (id != null && id.trim().isEmpty) {
    throw FormatException('$path.id must not be empty');
  }
  return id;
}

LocalizedText? _readLabel(Map<String, Object?> map, String path) {
  final label = map['label'];
  return label == null ? null : LocalizedText.fromJson(label, '$path.label');
}

LocalizedText? _readOptionalLabel(
  Map<String, Object?> map,
  String path,
  String key,
) {
  final value = map[key];
  return value == null ? null : LocalizedText.fromJson(value, '$path.$key');
}
