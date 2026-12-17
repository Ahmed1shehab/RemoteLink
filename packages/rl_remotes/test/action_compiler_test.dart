import 'package:rl_core/rl_core.dart';
import 'package:rl_protocol/rl_protocol.dart';
import 'package:rl_remotes/rl_remotes.dart';
import 'package:test/test.dart';

void main() {
  group('key chords', () {
    test('primary+T on macOS compiles to T down, T up, and modifier reset', () {
      final messages = compile(
        const RemoteKeyChordAction(<String>['primary', 't']),
        PlatformKind.macos,
      );

      expect(messages, hasLength(3));

      final down = messages[0] as KeyEvent;
      expect(down.hidUsage, HidKey.keyT);
      expect(down.pressed, isTrue);
      expect(down.modifiers, const Modifiers(Modifiers.leftMeta));

      final up = messages[1] as KeyEvent;
      expect(up.hidUsage, HidKey.keyT);
      expect(up.pressed, isFalse);
      expect(up.modifiers, const Modifiers(Modifiers.leftMeta));

      final reset = messages[2] as ModifierStateMessage;
      expect(reset.modifiers, Modifiers.none);
    });

    test('primary+T on Windows compiles to Ctrl+T', () {
      final messages = compile(
        parseRemoteAction(<String, Object?>{
          'type': 'key',
          'chord': 'primary+t',
        }),
        PlatformKind.windows,
      );

      final down = messages[0] as KeyEvent;
      expect(down.hidUsage, HidKey.keyT);
      expect(down.modifiers, const Modifiers(Modifiers.leftControl));
      expect(messages[2], isA<ModifierStateMessage>());
    });

    test('a plain key has no modifier reset', () {
      final messages = compile(
        const RemoteKeyChordAction(<String>['arrowUp']),
        PlatformKind.macos,
      );
      expect(messages, hasLength(2));
      expect((messages[0] as KeyEvent).modifiers, Modifiers.none);
      expect((messages[1] as KeyEvent).pressed, isFalse);
    });

    test('every known non-modifier key name resolves', () {
      for (final name in RemoteKeyNames.knownKeyNames) {
        final chord = RemoteKeyNames.resolve(
          <String>['primary', name],
          PlatformKind.windows,
        );
        expect(chord.hidUsage, RemoteKeyNames.usageFor(name));
        expect(
          chord.modifiers,
          const Modifiers(Modifiers.leftControl),
        );
      }
    });

    test('rejects unknown key names and multi-key chords', () {
      expect(
        () => compile(
          const RemoteKeyChordAction(<String>['definitelyNotAKey']),
          PlatformKind.macos,
        ),
        throwsFormatException,
      );
      expect(
        () => compile(
          const RemoteKeyChordAction(<String>['a', 'b']),
          PlatformKind.macos,
        ),
        throwsFormatException,
      );
    });
  });

  group('action types compile to existing messages', () {
    test('named shortcut', () {
      final messages = compile(
        const RemoteShortcutAction(NamedShortcut.copy),
        PlatformKind.macos,
      );
      expect(messages, hasLength(1));
      expect(
        (messages.single as NamedShortcutMessage).shortcut,
        NamedShortcut.copy,
      );
    });

    test('text', () {
      final messages = compile(
        const RemoteTextAction('مرحبا'),
        PlatformKind.macos,
      );
      expect(messages, hasLength(1));
      expect((messages.single as TextInput).text, 'مرحبا');
    });

    test('media', () {
      final messages = compile(
        const RemoteMediaAction(
          action: MediaAction.seekForward,
          seekSeconds: 15,
          preferKeySimulation: true,
        ),
        PlatformKind.macos,
      );
      final command = messages.single as MediaCommand;
      expect(command.action, MediaAction.seekForward);
      expect(command.seekSeconds, 15);
      expect(command.preferKeySimulation, isTrue);
    });

    test('volume', () {
      final messages = compile(
        const RemoteVolumeAction(mode: VolumeMode.relative, value: -0.1),
        PlatformKind.windows,
      );
      final command = messages.single as VolumeCommand;
      expect(command.mode, VolumeMode.relative);
      expect(command.value, closeTo(-0.1, 1e-6));
    });

    test('mouse click', () {
      final messages = compile(
        const RemoteMouseAction(button: MouseButton.right, clickCount: 2),
        PlatformKind.macos,
      );
      expect(messages, hasLength(2));
      final down = messages[0] as MouseButtonEvent;
      final up = messages[1] as MouseButtonEvent;
      expect(down.button, MouseButton.right);
      expect(down.pressed, isTrue);
      expect(down.clickCount, 2);
      expect(up.pressed, isFalse);
      expect(up.clickCount, 2);
    });

    test('scroll', () {
      final messages = compile(
        const RemoteScrollAction(
          linesY: -3,
          pixelsY: -120,
          isMomentum: true,
          isPrecise: false,
        ),
        PlatformKind.macos,
      );
      final scroll = messages.single as MouseScroll;
      expect(scroll.linesY, -3);
      expect(scroll.pixelsY, -120);
      expect(scroll.isMomentum, isTrue);
      expect(scroll.isPrecise, isFalse);
    });

    test('launch', () {
      final messages = compile(
        parseRemoteAction(<String, Object?>{
          'type': 'launch',
          'identifier': 'com.google.Chrome',
          'arguments': <String>['--new-window'],
        }),
        PlatformKind.macos,
      );
      final launch = messages.single as LaunchApplication;
      expect(launch.identifier, 'com.google.Chrome');
      expect(launch.arguments, <String>['--new-window']);
    });

    test('url replaces {param} and requires it when present', () {
      const action = RemoteUrlAction('https://www.twitch.tv/{param}');
      final messages = compile(
        action,
        PlatformKind.macos,
        parameter: 'somechannel',
      );
      expect((messages.single as OpenUrl).url,
          'https://www.twitch.tv/somechannel');
      expect(
        () => compile(action, PlatformKind.macos),
        throwsFormatException,
      );
      final literal = compile(
        const RemoteUrlAction('https://example.com'),
        PlatformKind.macos,
      );
      expect((literal.single as OpenUrl).url, 'https://example.com');
    });
  });

  group('sequences', () {
    test('keeps order and per-step delays in compileSteps', () {
      final action = parseRemoteAction(<String, Object?>{
        'type': 'sequence',
        'steps': <Object?>[
          <String, Object?>{
            'action': <String, Object?>{
              'type': 'key',
              'keys': <String>['primary', 'n'],
            },
          },
          <String, Object?>{
            'delayMs': 150,
            'action': <String, Object?>{
              'type': 'text',
              'text': 'hello',
            },
          },
        ],
      });

      final steps = compileSteps(action, PlatformKind.macos);
      expect(steps, hasLength(2));
      expect(steps[0].delayMs, 0);
      expect(steps[0].messages, hasLength(3));
      expect(steps[1].delayMs, 150);
      expect(steps[1].messages.single, isA<TextInput>());

      final flattened = compile(action, PlatformKind.macos);
      expect(flattened, hasLength(4));
      expect(flattened[3], isA<TextInput>());
    });

    test('a direct action step still parses', () {
      final action = parseRemoteAction(<String, Object?>{
        'type': 'sequence',
        'steps': <Object?>[
          <String, Object?>{
            'type': 'media',
            'action': 'playPause',
          },
        ],
      });
      expect(action, isA<RemoteSequenceAction>());
      final messages = compile(action, PlatformKind.macos);
      expect((messages.single as MediaCommand).action, MediaAction.playPause);
    });

    test('compiler rejects nested sequence', () {
      expect(
        () => compileSteps(
          const RemoteSequenceAction(<RemoteSequenceStep>[
            RemoteSequenceStep(
              action: RemoteSequenceAction(<RemoteSequenceStep>[
                RemoteSequenceStep(
                  action: RemoteTextAction('a'),
                ),
              ]),
            ),
          ]),
          PlatformKind.macos,
        ),
        throwsFormatException,
      );
    });
  });

  test('compiler emits only existing MessageType values', () {
    const existingTypes = <MessageType>{
      MessageType.keyEvent,
      MessageType.textInput,
      MessageType.namedShortcut,
      MessageType.modifierState,
      MessageType.mouseButton,
      MessageType.mouseScroll,
      MessageType.mediaCommand,
      MessageType.volumeCommand,
      MessageType.launchApplication,
      MessageType.openUrl,
    };
    final actions = <RemoteAction>[
      const RemoteKeyChordAction(<String>['primary', 't']),
      const RemoteShortcutAction(NamedShortcut.paste),
      const RemoteTextAction('hi'),
      const RemoteMediaAction(action: MediaAction.play),
      const RemoteVolumeAction(mode: VolumeMode.toggleMute),
      const RemoteMouseAction(),
      const RemoteScrollAction(pixelsY: 10),
      const RemoteLaunchAction(identifier: 'app'),
      const RemoteUrlAction('https://example.com'),
    ];
    for (final action in actions) {
      final messages = compile(action, PlatformKind.macos);
      for (final message in messages) {
        expect(existingTypes, contains(message.type));
      }
    }
  });
}
