import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:rl_core/rl_core.dart';

import 'capability.dart';
import 'control.dart';
import 'json_util.dart';
import 'localized_text.dart';

/// A complete remote, described as data and independent of Flutter.
///
/// The same definition drives the phone's generic remote screen, platform
/// visibility, capability gating, and the premium lock.
@immutable
final class RemoteDefinition {
  const RemoteDefinition({
    required this.id,
    required this.title,
    required this.icon,
    required this.platforms,
    required this.requiredCapabilities,
    this.premium = false,
    this.targetApp,
    required this.controls,
  });

  final String id;
  final LocalizedText title;
  final String icon;

  /// Desktop platforms this remote can drive.
  final Set<PlatformKind> platforms;

  /// Capabilities the connected computer must advertise.
  final Set<RemoteCapability> requiredCapabilities;

  /// Phone-side lock; the desktop never enforces this.
  final bool premium;

  /// Optional app this remote targets, e.g. `com.google.Chrome`.
  final String? targetApp;

  /// Controls in display order.
  final List<RemoteControl> controls;

  /// Alias for [controls], matching the plan's "layout" wording.
  List<RemoteControl> get layout => controls;

  bool supports(PlatformKind platform) => platforms.contains(platform);

  /// Protocol capability bits required by this remote.
  int get requiredCapabilityBits =>
      requiredCapabilities.fold<int>(0, (bits, cap) => bits | cap.bit);

  factory RemoteDefinition.parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('remote JSON does not parse: ${error.message}');
    }
    return RemoteDefinition.fromJson(decoded);
  }

  factory RemoteDefinition.fromJson(Object? json) {
    final map = readObject(json, 'remote');
    final id = readString(map['id'], 'remote.id');
    final icon = readString(map['icon'], 'remote.icon');
    final title = LocalizedText.fromJson(map['title'], 'remote.title');

    final rawPlatforms = readStringList(
      map['platforms'],
      'remote.platforms',
      allowEmpty: false,
    );
    final platforms = <PlatformKind>{};
    for (var i = 0; i < rawPlatforms.length; i++) {
      platforms.add(_parsePlatform(rawPlatforms[i], 'remote.platforms[$i]'));
    }

    final rawCapabilities = readStringList(
      map['requiredCapabilities'],
      'remote.requiredCapabilities',
    );
    final requiredCapabilities = <RemoteCapability>{
      for (var i = 0; i < rawCapabilities.length; i++)
        RemoteCapability.parse(
          rawCapabilities[i],
          'remote.requiredCapabilities[$i]',
        ),
    };

    final rawControls = readList(
      map['controls'] ?? map['layout'],
      'remote.controls',
    );
    if (rawControls.isEmpty) {
      throw const FormatException('remote.controls must not be empty');
    }
    final controls = <RemoteControl>[
      for (var i = 0; i < rawControls.length; i++)
        parseRemoteControl(rawControls[i], path: 'remote.controls[$i]'),
    ];

    final targetApp = readOptionalString(map['targetApp'], 'remote.targetApp');
    if (targetApp != null && targetApp.trim().isEmpty) {
      throw const FormatException('remote.targetApp must not be empty');
    }

    return RemoteDefinition(
      id: id,
      title: title,
      icon: icon,
      platforms: Set<PlatformKind>.unmodifiable(platforms),
      requiredCapabilities:
          Set<RemoteCapability>.unmodifiable(requiredCapabilities),
      premium: readBool(map['premium'], 'remote.premium', fallback: false),
      targetApp: targetApp,
      controls: List<RemoteControl>.unmodifiable(controls),
    );
  }
}

PlatformKind _parsePlatform(String raw, String path) {
  switch (normaliseToken(raw)) {
    case 'windows':
    case 'win':
      return PlatformKind.windows;
    case 'macos':
    case 'mac':
    case 'osx':
      return PlatformKind.macos;
    case 'linux':
      return PlatformKind.linux;
    default:
      throw FormatException('$path: unknown platform "$raw"');
  }
}
