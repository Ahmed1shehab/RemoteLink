import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:rl_core/rl_core.dart';
import 'package:rl_protocol/rl_protocol.dart';
import 'package:rl_remotes/rl_remotes.dart';
import 'package:test/test.dart';

Iterable<RemoteAction> _actions(RemoteControl control) sync* {
  switch (control) {
    case RemoteButton():
      yield control.action;
    case RemoteDpad():
      yield control.up;
      yield control.down;
      yield control.left;
      yield control.right;
      final center = control.center;
      if (center != null) yield center;
    case RemoteGrid():
      for (final item in control.items) {
        yield item.action;
      }
    case RemoteTextPrompt():
      final action = control.action;
      if (action != null) yield action;
    case RemoteScrollWheel():
    case RemoteAppList():
    case RemoteProcessList():
      break;
  }
}

Iterable<LocalizedText> _texts(RemoteDefinition definition) sync* {
  yield definition.title;
  for (final control in definition.controls) {
    final label = control.label;
    if (label != null) yield label;
    switch (control) {
      case RemoteButton():
        break;
      case RemoteDpad():
        break;
      case RemoteGrid():
        for (final item in control.items) {
          final itemLabel = item.label;
          if (itemLabel != null) yield itemLabel;
        }
      case RemoteTextPrompt():
        final placeholder = control.placeholder;
        if (placeholder != null) yield placeholder;
      case RemoteAppList():
        final placeholder = control.placeholder;
        if (placeholder != null) yield placeholder;
      case RemoteScrollWheel():
      case RemoteProcessList():
        break;
    }
  }
}

Future<List<RemoteDefinition>> _bundledRemotes() async {
  final libraryUri = await Isolate.resolvePackageUri(
    Uri.parse('package:rl_remotes/rl_remotes.dart'),
  );
  final packageRoot = Directory.fromUri(libraryUri!).parent.parent;
  final directory = Directory('${packageRoot.path}/assets/remotes');
  expect(directory.existsSync(), isTrue, reason: 'assets/remotes must exist');
  final files = directory
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  expect(files, isNotEmpty, reason: 'at least one remote JSON is bundled');
  return <RemoteDefinition>[
    for (final file in files) RemoteDefinition.parse(file.readAsStringSync()),
  ];
}

void main() {
  group('bundled remote JSON', () {
    late List<RemoteDefinition> definitions;

    setUpAll(() async {
      definitions = await _bundledRemotes();
    });

    test('every bundled remote parses', () {
      expect(
        definitions.map((definition) => definition.id).toSet(),
        containsAll(<String>['navigation', 'numpad', 'scroll_wheel', 'media']),
      );
    });

    test('every bundled remote has English and Arabic titles', () {
      for (final definition in definitions) {
        expect(definition.title.en.trim(), isNotEmpty);
        expect(definition.title.ar.trim(), isNotEmpty);
        expect(definition.title.en, isNot(equals(definition.title.ar)));
        for (final text in _texts(definition)) {
          expect(text.en.trim(), isNotEmpty);
          expect(text.ar.trim(), isNotEmpty);
        }
      }
    });

    test('every key name resolves and every definition compiles per platform',
        () {
      for (final definition in definitions) {
        expect(definition.platforms, isNotEmpty);
        for (final platform in definition.platforms) {
          expect(definition.supports(platform), isTrue);
          for (final control in definition.controls) {
            for (final action in _actions(control)) {
              final messages = compile(
                action,
                platform,
                parameter: 'test-param',
              );
              expect(
                messages,
                isNotEmpty,
                reason: '${definition.id} action produced no messages',
              );
            }
          }
        }
      }
    });

    test('bundled definitions keep platform and capability metadata', () {
      for (final definition in definitions) {
        expect(definition.icon.trim(), isNotEmpty);
        expect(definition.requiredCapabilities, isNotEmpty);
        expect(definition.controls, isNotEmpty);
        expect(definition.premium, isFalse);
      }
    });
  });

  group('definition JSON parsing', () {
    test('parses every control type and optional metadata', () {
      final definition = RemoteDefinition.parse(
        jsonEncode(<String, Object?>{
          'id': 'full',
          'title': <String, String>{'en': 'Full', 'ar': 'كامل'},
          'icon': 'grid',
          'platforms': <String>['windows', 'macos'],
          'requiredCapabilities': <String>[
            'keyboard',
            'commandRegistry',
          ],
          'premium': true,
          'targetApp': 'com.example.App',
          'controls': <Object?>[
            <String, Object?>{
              'type': 'button',
              'id': 'copy',
              'label': <String, String>{'en': 'Copy', 'ar': 'نسخ'},
              'action': <String, Object?>{'type': 'shortcut', 'name': 'copy'},
            },
            <String, Object?>{
              'type': 'dpad',
              'id': 'pad',
              'up': <String, Object?>{
                'type': 'key',
                'keys': <String>['arrowUp'],
              },
              'down': <String, Object?>{
                'type': 'key',
                'keys': <String>['arrowDown'],
              },
              'left': <String, Object?>{
                'type': 'key',
                'keys': <String>['arrowLeft'],
              },
              'right': <String, Object?>{
                'type': 'key',
                'keys': <String>['arrowRight'],
              },
            },
            <String, Object?>{
              'type': 'grid',
              'id': 'g',
              'columns': 2,
              'items': <Object?>[
                <String, Object?>{
                  'label': <String, String>{'en': 'One', 'ar': 'واحد'},
                  'action': <String, Object?>{
                    'type': 'text',
                    'text': 'hello',
                  },
                },
              ],
            },
            <String, Object?>{
              'type': 'scrollWheel',
              'id': 'wheel',
              'label': <String, String>{'en': 'Wheel', 'ar': 'عجلة'},
            },
            <String, Object?>{
              'type': 'textPrompt',
              'id': 'prompt',
              'label': <String, String>{'en': 'Prompt', 'ar': 'إدخال'},
              'placeholder': <String, String>{'en': 'Type', 'ar': 'اكتب'},
              'action': <String, Object?>{
                'type': 'url',
                'url': 'https://example.com/{param}',
              },
            },
            <String, Object?>{
              'type': 'appList',
              'id': 'apps',
              'label': <String, String>{'en': 'Apps', 'ar': 'التطبيقات'},
              'placeholder': <String, String>{'en': 'Search', 'ar': 'بحث'},
            },
            <String, Object?>{
              'type': 'processList',
              'id': 'processes',
              'label': <String, String>{'en': 'Processes', 'ar': 'العمليات'},
            },
          ],
        }),
      );

      expect(definition.id, 'full');
      expect(definition.title.resolve('ar'), 'كامل');
      expect(definition.title.resolve('en'), 'Full');
      expect(definition.icon, 'grid');
      expect(definition.platforms,
          <PlatformKind>{PlatformKind.windows, PlatformKind.macos});
      expect(definition.supports(PlatformKind.linux), isFalse);
      expect(
        definition.requiredCapabilities,
        <RemoteCapability>{
          RemoteCapability.keyboard,
          RemoteCapability.commandRegistry,
        },
      );
      expect(definition.requiredCapabilityBits,
          Capabilities.keyboard | Capabilities.commandRegistry);
      expect(definition.premium, isTrue);
      expect(definition.targetApp, 'com.example.App');
      expect(definition.layout, hasLength(7));
      expect(definition.controls[0], isA<RemoteButton>());
      expect(definition.controls[1], isA<RemoteDpad>());
      expect(definition.controls[2], isA<RemoteGrid>());
      expect(definition.controls[3], isA<RemoteScrollWheel>());
      expect(definition.controls[4], isA<RemoteTextPrompt>());
      expect(definition.controls[5], isA<RemoteAppList>());
      expect(definition.controls[6], isA<RemoteProcessList>());
    });

    test('rejects a missing Arabic title', () {
      expect(
        () => RemoteDefinition.parse(
          jsonEncode(<String, Object?>{
            'id': 'no-ar',
            'title': <String, String>{'en': 'No Arabic'},
            'icon': 'x',
            'platforms': <String>['macos'],
            'requiredCapabilities': <String>[],
            'controls': <Object?>[
              <String, Object?>{
                'type': 'button',
                'label': <String, String>{'en': 'Go', 'ar': 'اذهب'},
                'action': <String, Object?>{
                  'type': 'key',
                  'keys': <String>['enter'],
                },
              },
            ],
          }),
        ),
        throwsFormatException,
      );
    });

    test('rejects unknown platform, capability, control, and action', () {
      expect(
        () => RemoteDefinition.parse(
          jsonEncode(<String, Object?>{
            'id': 'bad-platform',
            'title': <String, String>{'en': 'Bad', 'ar': 'سيئ'},
            'icon': 'x',
            'platforms': <String>['amiga'],
            'requiredCapabilities': <String>[],
            'controls': <Object?>[],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => RemoteDefinition.parse(
          jsonEncode(<String, Object?>{
            'id': 'bad-cap',
            'title': <String, String>{'en': 'Bad', 'ar': 'سيئ'},
            'icon': 'x',
            'platforms': <String>['macos'],
            'requiredCapabilities': <String>['telepathy'],
            'controls': <Object?>[
              <String, Object?>{
                'type': 'button',
                'label': <String, String>{'en': 'Go', 'ar': 'اذهب'},
                'action': <String, Object?>{
                  'type': 'key',
                  'keys': <String>['enter'],
                },
              },
            ],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => parseRemoteControl(<String, Object?>{'type': 'joystick'}),
        throwsFormatException,
      );
      expect(
        () => parseRemoteAction(<String, Object?>{'type': 'teleport'}),
        throwsFormatException,
      );
    });

    test('rejects sequences over the eight-step and 2000 ms bounds', () {
      final nineSteps = <Object?>[
        for (var i = 0; i < 9; i++)
          <String, Object?>{
            'action': <String, Object?>{
              'type': 'key',
              'keys': <String>['enter'],
            },
          },
      ];
      expect(
        () => parseRemoteAction(<String, Object?>{
          'type': 'sequence',
          'steps': nineSteps,
        }),
        throwsFormatException,
      );
      expect(
        () => parseRemoteAction(<String, Object?>{
          'type': 'sequence',
          'steps': <Object?>[
            <String, Object?>{
              'delayMs': 2001,
              'action': <String, Object?>{
                'type': 'key',
                'keys': <String>['enter'],
              },
            },
          ],
        }),
        throwsFormatException,
      );
    });
  });
}
