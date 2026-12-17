import 'package:meta/meta.dart';

import 'json_util.dart';

/// A string the UI shows in English or Arabic.
///
/// Both languages are required on purpose: a remote missing its Arabic title
/// would silently fall back to English on an Arabic phone, which is the kind of
/// half-translated UI this type exists to prevent.
@immutable
final class LocalizedText {
  const LocalizedText({required this.en, required this.ar});

  final String en;
  final String ar;

  factory LocalizedText.fromJson(Object? json, String path) {
    final map = readObject(json, path);
    return LocalizedText(
      en: readString(map['en'], '$path.en'),
      ar: readString(map['ar'], '$path.ar'),
    );
  }

  String resolve(String languageCode) =>
      languageCode.toLowerCase().startsWith('ar') ? ar : en;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalizedText && other.en == en && other.ar == ar);

  @override
  int get hashCode => Object.hash(en, ar);

  @override
  String toString() => 'LocalizedText(en: $en, ar: $ar)';
}
