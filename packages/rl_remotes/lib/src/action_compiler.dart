import 'package:meta/meta.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_protocol/rl_protocol.dart';

import 'action.dart';
import 'key_chord.dart';

/// One scheduled chunk of compiled messages.
///
/// [delayMs] is how long to wait before sending [messages]. A plain action is a
/// single step with no delay; a sequence keeps its per-step delays here because
/// the wire has no wait message and this package is pure (it never sleeps).
@immutable
final class CompiledActionStep {
  const CompiledActionStep({required this.messages, this.delayMs = 0});

  final List<Message> messages;
  final int delayMs;
}

/// Compiles [action] for [platform] into existing protocol messages.
///
/// `{param}` in a URL action is replaced with [parameter]. Passing a parameter
/// when the action has no placeholder is harmless.
List<Message> compile(
  RemoteAction action,
  PlatformKind platform, {
  String? parameter,
}) {
  return <Message>[
    for (final step in compileSteps(
      action,
      platform,
      parameter: parameter,
    ))
      ...step.messages,
  ];
}

/// Compiles [action] into ordered steps, preserving sequence delays.
List<CompiledActionStep> compileSteps(
  RemoteAction action,
  PlatformKind platform, {
  String? parameter,
}) {
  switch (action) {
    case RemoteSequenceAction():
      if (action.steps.isEmpty) {
        throw const FormatException('sequence must have at least one step');
      }
      if (action.steps.length > maxSequenceSteps) {
        throw FormatException(
          'sequence has ${action.steps.length} steps; max is $maxSequenceSteps',
        );
      }
      final compiled = <CompiledActionStep>[];
      for (var i = 0; i < action.steps.length; i++) {
        final step = action.steps[i];
        if (step.action is RemoteSequenceAction) {
          throw FormatException('sequence step $i is itself a sequence');
        }
        if (step.delayMs < 0 || step.delayMs > maxSequenceDelayMs) {
          throw FormatException(
            'sequence step $i delay ${step.delayMs}ms is out of range '
            '0..$maxSequenceDelayMs',
          );
        }
        compiled.add(
          CompiledActionStep(
            messages: List<Message>.unmodifiable(
              compile(step.action, platform, parameter: parameter),
            ),
            delayMs: step.delayMs,
          ),
        );
      }
      return List<CompiledActionStep>.unmodifiable(compiled);
    default:
      return <CompiledActionStep>[
        CompiledActionStep(
          messages: List<Message>.unmodifiable(
            _compileSingle(action, platform, parameter: parameter),
          ),
        ),
      ];
  }
}

List<Message> _compileSingle(
  RemoteAction action,
  PlatformKind platform, {
  String? parameter,
}) {
  switch (action) {
    case RemoteKeyChordAction():
      final chord = RemoteKeyNames.resolve(action.keys, platform);
      return <Message>[
        KeyEvent(
          hidUsage: chord.hidUsage,
          pressed: true,
          modifiers: chord.modifiers,
        ),
        KeyEvent(
          hidUsage: chord.hidUsage,
          pressed: false,
          modifiers: chord.modifiers,
        ),
        if (!chord.modifiers.isEmpty)
          const ModifierStateMessage(Modifiers.none),
      ];

    case RemoteShortcutAction():
      return <Message>[NamedShortcutMessage(action.shortcut)];

    case RemoteTextAction():
      return <Message>[TextInput(action.text)];

    case RemoteMediaAction():
      return <Message>[
        MediaCommand(
          action: action.action,
          seekSeconds: action.seekSeconds,
          preferKeySimulation: action.preferKeySimulation,
        ),
      ];

    case RemoteVolumeAction():
      return <Message>[
        VolumeCommand(mode: action.mode, value: action.value),
      ];

    case RemoteMouseAction():
      return <Message>[
        MouseButtonEvent(
          button: action.button,
          pressed: true,
          clickCount: action.clickCount,
        ),
        MouseButtonEvent(
          button: action.button,
          pressed: false,
          clickCount: action.clickCount,
        ),
      ];

    case RemoteScrollAction():
      return <Message>[
        MouseScroll(
          linesX: action.linesX,
          linesY: action.linesY,
          pixelsX: action.pixelsX,
          pixelsY: action.pixelsY,
          isMomentum: action.isMomentum,
          isPrecise: action.isPrecise,
        ),
      ];

    case RemoteLaunchAction():
      return <Message>[
        LaunchApplication(
          identifier: action.identifier,
          arguments: action.arguments,
        ),
      ];

    case RemoteUrlAction():
      return <Message>[OpenUrl(_resolveTemplate(action.template, parameter))];

    case RemoteSequenceAction():
      throw const FormatException('nested sequences are not allowed');
  }
}

String _resolveTemplate(String template, String? parameter) {
  if (!template.contains('{param}')) return template;
  if (parameter == null) {
    throw FormatException(
      'URL "$template" needs a parameter but none was provided',
    );
  }
  return template.replaceAll('{param}', parameter);
}
