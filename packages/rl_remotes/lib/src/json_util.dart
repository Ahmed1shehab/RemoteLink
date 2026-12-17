/// Small, strict readers for the JSON remote-definition format.
///
/// Every failure names the path it happened at so a malformed bundled asset points
/// straight at the bad field instead of throwing a bare cast error.
library;

Map<String, Object?> readObject(Object? value, String path) {
  if (value is! Map<String, Object?>) {
    throw FormatException('$path must be an object');
  }
  return value;
}

List<Object?> readList(Object? value, String path) {
  if (value is! List<Object?>) {
    throw FormatException('$path must be a list');
  }
  return value;
}

String readString(Object? value, String path) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$path must be a non-empty string');
  }
  return value;
}

String? readOptionalString(Object? value, String path) {
  if (value == null) return null;
  if (value is! String) throw FormatException('$path must be a string');
  return value;
}

bool readBool(Object? value, String path, {bool? fallback}) {
  if (value == null && fallback != null) return fallback;
  if (value is! bool) throw FormatException('$path must be a boolean');
  return value;
}

int readInt(Object? value, String path, {int? fallback}) {
  if (value == null && fallback != null) return fallback;
  if (value is! int) throw FormatException('$path must be an integer');
  return value;
}

int readIntInRange(
  Object? value,
  String path, {
  int? fallback,
  required int min,
  required int max,
}) {
  final result = readInt(value, path, fallback: fallback);
  if (result < min || result > max) {
    throw FormatException('$path must be between $min and $max, got $result');
  }
  return result;
}

double readDouble(Object? value, String path, {double? fallback}) {
  if (value == null && fallback != null) return fallback;
  if (value is! num) throw FormatException('$path must be a number');
  return value.toDouble();
}

List<String> readStringList(
  Object? value,
  String path, {
  bool allowEmpty = true,
}) {
  final list = readList(value, path);
  final strings = <String>[
    for (var i = 0; i < list.length; i++) readString(list[i], '$path[$i]'),
  ];
  if (!allowEmpty && strings.isEmpty) {
    throw FormatException('$path must not be empty');
  }
  return List<String>.unmodifiable(strings);
}

String normaliseToken(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
