import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remotelink_mobile/src/app/app_icons.dart';
import 'package:remotelink_mobile/src/app/modern_ui.dart';
import 'package:remotelink_mobile/src/app/theme.dart';
import 'package:remotelink_mobile/src/app/tokens.dart';

final Set<double> _allowedRadiusLiterals = <double>{12, 20, 999};

final RegExp _radiusLiteralPattern = RegExp(
  r'\b(?:Border)?Radius\.circular\(\s*([0-9]+(?:\.[0-9]+)?)\s*,?\s*\)',
);

/// Strips `//` line comments while preserving line numbers.
String _stripLineComments(String source) => source.split('\n').map((line) {
      final commentStart = line.indexOf('//');
      return commentStart == -1 ? line : line.substring(0, commentStart);
    }).join('\n');

/// Returns every `BorderRadius.circular(<n>)` or `Radius.circular(<n>)`
/// numeric literal in [source] whose value is not in `{12, 20, 999}`.
List<String> _findDisallowedRadiusLiterals(String source) {
  final stripped = _stripLineComments(source);
  final offenders = <String>[];
  for (final match in _radiusLiteralPattern.allMatches(stripped)) {
    final raw = match.group(1)!;
    final value = double.parse(raw);
    if (!_allowedRadiusLiterals.contains(value)) {
      final lineNumber =
          '\n'.allMatches(stripped.substring(0, match.start)).length + 1;
      offenders.add('line $lineNumber: ${match.group(0)}');
    }
  }
  return offenders;
}

Directory _resolveAppsDirectory() {
  var current = Directory.current.absolute;
  for (var depth = 0; depth < 6; depth++) {
    final direct = Directory('${current.path}/apps');
    if (Directory('${direct.path}/mobile').existsSync() &&
        Directory('${direct.path}/desktop').existsSync()) {
      return direct;
    }
    if (Directory('${current.path}/mobile').existsSync() &&
        Directory('${current.path}/desktop').existsSync()) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) break;
    current = parent;
  }
  throw StateError(
      'Could not locate apps/ directory from ${Directory.current.path}');
}

const Set<String> _skippedDirectoryNames = <String>{
  '.dart_tool',
  '.gradle',
  '.symlinks',
  'DerivedData',
  'Pods',
  'build',
  'ephemeral',
  'xcuserdata',
};

const Set<String> _binaryExtensions = <String>{
  '.a',
  '.dylib',
  '.gif',
  '.icns',
  '.ico',
  '.jar',
  '.jpeg',
  '.jpg',
  '.otf',
  '.pdf',
  '.png',
  '.so',
  '.ttf',
  '.webp',
  '.woff',
  '.woff2',
  '.zip',
};

Iterable<File> _walkSourceFiles(Directory root) sync* {
  for (final entity in root.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (entity is Directory) {
      if (_skippedDirectoryNames.contains(name)) continue;
      yield* _walkSourceFiles(entity);
    } else if (entity is File) {
      final lower = name.toLowerCase();
      if (_binaryExtensions.any(lower.endsWith)) continue;
      yield entity;
    }
  }
}

void main() {
  group('design tokens', () {
    test('spacing scale matches the 4 pt grid', () {
      expect(
        <double>[
          AppSpacing.s4,
          AppSpacing.s8,
          AppSpacing.s12,
          AppSpacing.s16,
          AppSpacing.s20,
          AppSpacing.s24,
          AppSpacing.s32,
        ],
        <double>[4, 8, 12, 16, 20, 24, 32],
      );
      expect(AppSpacing.screenMargin, 16);
      expect(AppSpacing.screenMarginWide, 20);
      expect(AppSpacing.sectionGap, 32);
      expect(AppSpacing.rowVertical, 12);
      expect(AppSpacing.rowHorizontal, 16);
    });

    test('radii expose only control (12), card (20), and capsule (999)', () {
      expect(AppRadii.control, 12);
      expect(AppRadii.card, 20);
      expect(AppRadii.capsule, 999);
      expect(AppRadii.controlBorder, BorderRadius.circular(12));
      expect(AppRadii.cardBorder, BorderRadius.circular(20));
      expect(AppRadii.capsuleBorder, BorderRadius.circular(999));
      expect(
        AppRadii.sheetTopBorder,
        const BorderRadius.vertical(top: Radius.circular(20)),
      );
    });

    test('iOS type scale matches DESIGN_DECISIONS.md', () {
      expect(AppTypeScale.largeTitle.fontSize, 34);
      expect(AppTypeScale.largeTitle.height, closeTo(41 / 34, 1e-6));
      expect(AppTypeScale.largeTitle.fontWeight, FontWeight.w700);
      expect(AppTypeScale.largeTitle.letterSpacing, -0.4);

      expect(AppTypeScale.title2.fontSize, 22);
      expect(AppTypeScale.title2.height, closeTo(28 / 22, 1e-6));
      expect(AppTypeScale.title2.fontWeight, FontWeight.w600);

      expect(AppTypeScale.headline.fontSize, 17);
      expect(AppTypeScale.headline.height, closeTo(22 / 17, 1e-6));
      expect(AppTypeScale.headline.fontWeight, FontWeight.w600);

      expect(AppTypeScale.body.fontSize, 17);
      expect(AppTypeScale.body.height, closeTo(22 / 17, 1e-6));
      expect(AppTypeScale.body.fontWeight, FontWeight.w400);

      expect(AppTypeScale.subheadline.fontSize, 15);
      expect(AppTypeScale.subheadline.height, closeTo(20 / 15, 1e-6));
      expect(AppTypeScale.subheadline.fontWeight, FontWeight.w400);

      expect(AppTypeScale.footnote.fontSize, 13);
      expect(AppTypeScale.footnote.height, closeTo(18 / 13, 1e-6));
      expect(AppTypeScale.footnote.fontWeight, FontWeight.w400);

      expect(AppTypeScale.caption.fontSize, 12);
      expect(AppTypeScale.caption.height, closeTo(16 / 12, 1e-6));
      expect(AppTypeScale.caption.fontWeight, FontWeight.w400);

      expect(
        AppTypeScale.tabularFigures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('theme.dart and modern_ui.dart read from tokens.dart', () {
      final themeSource = File('lib/src/app/theme.dart').readAsStringSync();
      final modernUiSource =
          File('lib/src/app/modern_ui.dart').readAsStringSync();

      expect(themeSource, contains("import 'tokens.dart';"));
      expect(themeSource, contains('AppRadii.'));
      expect(themeSource, contains('AppSpacing.'));
      expect(themeSource, contains('AppTypeScale.'));

      expect(modernUiSource, contains("import 'tokens.dart';"));
      expect(modernUiSource, contains('AppRadii.'));
      expect(modernUiSource, contains('AppSpacing.'));

      for (final brightness in Brightness.values) {
        final theme = remoteLinkTheme(brightness);
        expect(
          (theme.cardTheme.shape! as RoundedRectangleBorder).borderRadius,
          AppRadii.cardBorder,
        );
        expect(
          (theme.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
          AppRadii.cardBorder,
        );
        expect(
          (theme.bottomSheetTheme.shape! as RoundedRectangleBorder)
              .borderRadius,
          AppRadii.sheetTopBorder,
        );
        expect(
          (theme.snackBarTheme.shape! as RoundedRectangleBorder).borderRadius,
          AppRadii.controlBorder,
        );
        expect(
          (theme.inputDecorationTheme.border! as OutlineInputBorder)
              .borderRadius,
          AppRadii.controlBorder,
        );
        expect(theme.textTheme.headlineLarge?.fontSize, 34);
        expect(theme.textTheme.titleLarge?.fontSize, 22);
        expect(theme.textTheme.titleMedium?.fontSize, 17);
        expect(theme.textTheme.bodyLarge?.fontSize, 17);
        expect(theme.textTheme.bodyMedium?.fontSize, 15);
        expect(theme.textTheme.bodySmall?.fontSize, 13);
        expect(theme.textTheme.labelSmall?.fontSize, 12);
      }
    });

    testWidgets('shared widgets apply token radii', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: remoteLinkTheme(Brightness.dark),
          home: Scaffold(
            body: const AppSectionCard(child: Text('Card')),
            bottomNavigationBar: LiquidNavigationBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: const <LiquidNavDestination>[
                LiquidNavDestination(
                  icon: AppIcons.mouse,
                  selectedIcon: AppIcons.mouse,
                  label: 'Touchpad',
                ),
                LiquidNavDestination(
                  icon: AppIcons.keyboard,
                  selectedIcon: AppIcons.keyboard,
                  label: 'Keyboard',
                ),
              ],
            ),
          ),
        ),
      );

      final cardMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppSectionCard),
          matching: find.byType(Material),
        ),
      );
      expect(
        (cardMaterial.shape! as RoundedRectangleBorder).borderRadius,
        AppRadii.cardBorder,
      );

      final barClip = tester.widget<ClipRRect>(
        find.descendant(
          of: find.byType(LiquidNavigationBar),
          matching: find.byType(ClipRRect),
        ),
      );
      expect(barClip.borderRadius, AppRadii.capsuleBorder);
    });
  });

  group('single accent colour', () {
    test('stray second accent does not appear anywhere in apps/', () {
      // Built from pieces so this test file itself contains no stray hex.
      final forbiddenHex = const <String>['007', 'acc'].join();
      final pattern = RegExp(forbiddenHex, caseSensitive: false);
      final appsDir = _resolveAppsDirectory();
      final offenders = <String>[];
      var scannedFiles = 0;

      for (final file in _walkSourceFiles(appsDir)) {
        scannedFiles++;
        final content = utf8.decode(
          file.readAsBytesSync(),
          allowMalformed: true,
        );
        if (!pattern.hasMatch(content)) continue;
        final lines = content.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (pattern.hasMatch(lines[i])) {
            offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }

      expect(scannedFiles, greaterThan(50));
      expect(offenders, isEmpty);
    });

    test('watch Theme.swift dotGlow uses primary and pending is amber', () {
      final watchTheme =
          File('ios/RemoteLinkWatch/Theme.swift').readAsStringSync();

      expect(
        RegExp(r'static\s+let\s+dotGlow\s*=\s*primary\b').hasMatch(watchTheme),
        isTrue,
        reason: 'Theme.dotGlow should alias Theme.primary',
      );

      final pendingMatch = RegExp(
        r'static\s+let\s+pending\s*=\s*Color\(hex:\s*0x([0-9A-Fa-f]{6})\)',
      ).firstMatch(watchTheme);
      expect(
        pendingMatch,
        isNotNull,
        reason: 'Theme.pending should define a 6-digit hex colour',
      );
      final rgb = int.parse(pendingMatch!.group(1)!, radix: 16);
      final red = (rgb >> 16) & 0xFF;
      final green = (rgb >> 8) & 0xFF;
      final blue = rgb & 0xFF;
      expect(
        red >= 0xE0 && green >= 0x90 && green < red && blue < green,
        isTrue,
        reason: 'Theme.pending (0x${pendingMatch.group(1)}) should be amber '
            '(high red, medium-high green, low blue)',
      );
    });
  });

  group('border radius discipline', () {
    test('detector flags disallowed literals and accepts 12, 20, 999', () {
      expect(
        _findDisallowedRadiusLiterals('BorderRadius.circular(16)'),
        hasLength(1),
      );
      expect(
        _findDisallowedRadiusLiterals('BorderRadius.circular(8.0)'),
        hasLength(1),
      );
      expect(
        _findDisallowedRadiusLiterals('BorderRadius.circular(\n  24,\n)'),
        hasLength(1),
      );
      expect(
        _findDisallowedRadiusLiterals('Radius.circular(28)'),
        hasLength(1),
      );
      expect(
        _findDisallowedRadiusLiterals(
          'BorderRadius.circular(12)\n'
          'BorderRadius.circular(12.0)\n'
          'BorderRadius.circular(20)\n'
          'BorderRadius.circular(999)\n'
          'BorderRadius.circular(AppRadii.card)\n'
          '// BorderRadius.circular(16)',
        ),
        isEmpty,
      );
    });

    test(
      'no BorderRadius.circular literal outside tokens.dart other than 12/20/999',
      () {
        final offenders = <String>[];
        var scannedFiles = 0;

        for (final file in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
          final normalized = file.path.replaceAll('\\', '/');
          if (normalized.endsWith('lib/src/app/tokens.dart')) continue;
          scannedFiles++;
          for (final hit in _findDisallowedRadiusLiterals(
            file.readAsStringSync(),
          )) {
            offenders.add('$normalized:$hit');
          }
        }

        expect(scannedFiles, greaterThan(10));
        expect(offenders, isEmpty);
      },
    );
  });
}
