import 'package:flutter/material.dart';

/// Spacing grid (multiples of 4 pt) from `docs/design/DESIGN_DECISIONS.md` §5.
///
/// Screen margins are 16 pt (20 pt on wide / Pro Max phones), section gaps are
/// 32 pt, and grouped rows pad 12 pt vertically and 16 pt horizontally.
abstract final class AppSpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  /// Standard horizontal screen margin.
  static const double screenMargin = s16;

  /// Horizontal screen margin on wide (Pro Max) phones.
  static const double screenMarginWide = s20;

  /// Vertical gap between top-level sections.
  static const double sectionGap = s32;

  /// Standard vertical row padding.
  static const double rowVertical = s12;

  /// Standard horizontal row padding.
  static const double rowHorizontal = s16;
}

/// Corner radii allowed across the mobile app.
///
/// Only three values exist — controls (`12`), cards and sheets (`20`), and
/// full capsules (`999`) — enforced by `test/design_tokens_test.dart`.
abstract final class AppRadii {
  /// Controls, buttons, inputs, icon tiles, chips, and thumbnails (12 pt).
  static const double control = 12;

  /// Cards, dialogs, sheets, and major surfaces (20 pt).
  static const double card = 20;

  /// Full pill / capsule (999 pt).
  static const double capsule = 999;

  static const Radius controlRadius = Radius.circular(control);
  static const Radius cardRadius = Radius.circular(card);
  static const Radius capsuleRadius = Radius.circular(capsule);

  static const BorderRadius controlBorder = BorderRadius.all(controlRadius);
  static const BorderRadius cardBorder = BorderRadius.all(cardRadius);
  static const BorderRadius capsuleBorder = BorderRadius.all(capsuleRadius);

  /// Rounded top corners for modal bottom sheets.
  static const BorderRadius sheetTopBorder = BorderRadius.vertical(
    top: cardRadius,
  );
}

/// The iOS Dynamic Type scale from `docs/design/DESIGN_DECISIONS.md` §4.
///
/// Colours are intentionally omitted so every style inherits its ink from the
/// active [ColorScheme] in both light and dark themes.
abstract final class AppTypeScale {
  /// Large Title — 34 / 41 bold, −0.4 tracking.
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    height: 41 / 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  /// Title 2 — 22 / 28 semibold.
  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
  );

  /// Headline — 17 / 22 semibold.
  static const TextStyle headline = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
  );

  /// Body — 17 / 22 regular.
  static const TextStyle body = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w400,
  );

  /// Subheadline — 15 / 20 regular.
  static const TextStyle subheadline = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w400,
  );

  /// Footnote — 13 / 18 regular.
  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  /// Caption — 12 / 16 regular.
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w400,
  );

  /// Tabular lining figures for codes, IPs, transfer sizes, and speeds.
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];
}
