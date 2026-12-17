import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';
import 'tokens.dart';

/// The app's colour scheme and the rules that keep it legible.
///
/// Pulled out of `main.dart` so `test/contrast_test.dart` can measure the
/// *same* schemes the app runs with. A contrast test against a scheme
/// constructed separately in the test file proves nothing about what ships.
///
/// The desktop app carries its own copy. That duplication is deliberate rather
/// than an oversight: `packages/` may not import Flutter (CONTRIBUTING §1), so
/// there is nowhere below `apps/` for a `ThemeData` to live, and inventing a
/// shared Flutter package to hold thirty lines of colour would be the larger
/// mistake. The palette is the thing that has to match, and it is written out
/// identically in each.
/// The navy the logo is drawn on, and the colour the whole app is built from.
///
/// Sampled from `assets/brand/logo.png` rather than picked to taste: the mark
/// is a white monitor-and-phone glyph on this field, and the app that opens
/// underneath it should look like the icon the user tapped. What shipped before
/// was `#5B5CE2`, an indigo that appears nowhere in the artwork, so every
/// accent in both apps disagreed with the icon on the Dock and the home screen.
const Color kBrandNavy = Color(0xFF1B2438);

/// The other half of the mark.
const Color kBrandWhite = Color(0xFFFFFFFF);

/// Light: navy ink and navy accents on white paper.
///
/// Written out rather than generated with `ColorScheme.fromSeed`. Material's
/// tonal palette takes the hue and discards the rest, so seeding it with the
/// navy produced a mid-blue at the tones the roles actually use — a scheme in
/// the right family and the wrong key, which is the failure the seed was
/// supposed to prevent. Every pair below is measured by `test/contrast_test.dart`
/// against the 4.5:1 minimum in both themes.
const ColorScheme _light = ColorScheme(
  brightness: Brightness.light,
  primary: kBrandNavy,
  onPrimary: kBrandWhite,
  primaryContainer: Color(0xFFD7E0EF),
  onPrimaryContainer: Color(0xFF101827),
  secondary: Color(0xFF3B4761),
  onSecondary: kBrandWhite,
  secondaryContainer: Color(0xFFDFE5F0),
  onSecondaryContainer: Color(0xFF161E2E),
  tertiary: Color(0xFF2F5480),
  onTertiary: kBrandWhite,
  tertiaryContainer: Color(0xFFD6E4F5),
  onTertiaryContainer: Color(0xFF0E2942),
  error: Color(0xFFB3261E),
  onError: kBrandWhite,
  errorContainer: Color(0xFFF9DEDC),
  onErrorContainer: Color(0xFF410E0B),
  surface: kBrandWhite,
  onSurface: Color(0xFF111827),
  onSurfaceVariant: Color(0xFF4A5568),
  surfaceContainerLowest: kBrandWhite,
  surfaceContainerLow: Color(0xFFF7F9FC),
  surfaceContainer: Color(0xFFF1F4F9),
  surfaceContainerHigh: Color(0xFFE9EDF5),
  surfaceContainerHighest: Color(0xFFE1E7F1),
  outline: Color(0xFF6B7688),
  outlineVariant: Color(0xFFC8D0DE),
  inverseSurface: kBrandNavy,
  onInverseSurface: Color(0xFFF1F4F9),
  inversePrimary: Color(0xFFB6C8E6),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

/// Dark: white ink on the logo's own navy, taken most of the way to black.
///
/// The surfaces are the brand colour here, so `primary` cannot also be the
/// navy — it would vanish into the page. It becomes a light tint of the same
/// hue, which is what Material expects of a dark scheme and keeps filled
/// buttons legible without introducing a second colour family.
///
/// The surfaces sit far darker than a stock Material dark scheme, and that is
/// the point: this is the theme the app opens in, it is held a few inches from
/// the face in a dark room, and the gesture surface is the largest object on
/// the screen. A mid-navy page at that size is a lamp. The hue is still the
/// logo's — every value below is the same navy, just carried down in tone —
/// so nothing in the palette drifts away from the mark.
const ColorScheme _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFB6C8E6),
  onPrimary: Color(0xFF121E33),
  primaryContainer: Color(0xFF2A3852),
  onPrimaryContainer: Color(0xFFD9E3F5),
  secondary: Color(0xFFB2BED4),
  onSecondary: kBrandNavy,
  secondaryContainer: Color(0xFF333F55),
  onSecondaryContainer: Color(0xFFDCE4F2),
  tertiary: Color(0xFF9FC2E8),
  onTertiary: Color(0xFF0E2942),
  tertiaryContainer: Color(0xFF2B4763),
  onTertiaryContainer: Color(0xFFD3E4F8),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  errorContainer: Color(0xFF8C1D18),
  onErrorContainer: Color(0xFFF9DEDC),
  surface: Color(0xFF0D1119),
  onSurface: Color(0xFFE7ECF5),
  onSurfaceVariant: Color(0xFFB3BDCE),
  surfaceContainerLowest: Color(0xFF05070B),
  surfaceContainerLow: Color(0xFF11161F),
  surfaceContainer: Color(0xFF151B26),
  surfaceContainerHigh: Color(0xFF1B222E),
  surfaceContainerHighest: Color(0xFF232B39),
  outline: Color(0xFF8894A8),
  outlineVariant: Color(0xFF39435A),
  inverseSurface: Color(0xFFE7ECF5),
  onInverseSurface: kBrandNavy,
  inversePrimary: Color(0xFF3B4761),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

/// The page behind the cards, a shade off the card surface in both themes.
const Color _lightCanvas = Color(0xFFF4F6FA);
const Color _darkCanvas = Color(0xFF06080C);

ColorScheme remoteLinkColorScheme(Brightness brightness) =>
    brightness == Brightness.dark ? _dark : _light;

ThemeData remoteLinkTheme(Brightness brightness) {
  final scheme = remoteLinkColorScheme(brightness);
  final dark = brightness == Brightness.dark;
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    brightness: brightness,
  );

  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: dark ? _darkCanvas : _lightCanvas,
    canvasColor: dark ? _darkCanvas : _lightCanvas,
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.merge(
        AppTypeScale.largeTitle,
      ),
      headlineMedium: base.textTheme.headlineMedium?.merge(
        AppTypeScale.largeTitle,
      ),
      headlineSmall: base.textTheme.headlineSmall?.merge(
        AppTypeScale.title2,
      ),
      titleLarge: base.textTheme.titleLarge?.merge(
        AppTypeScale.title2,
      ),
      titleMedium: base.textTheme.titleMedium?.merge(
        AppTypeScale.headline,
      ),
      titleSmall: base.textTheme.titleSmall?.merge(
        AppTypeScale.subheadline.copyWith(fontWeight: FontWeight.w600),
      ),
      bodyLarge: base.textTheme.bodyLarge?.merge(
        AppTypeScale.body,
      ),
      bodyMedium: base.textTheme.bodyMedium?.merge(
        AppTypeScale.subheadline,
      ),
      bodySmall: base.textTheme.bodySmall?.merge(
        AppTypeScale.footnote.copyWith(color: scheme.onSurfaceVariant),
      ),
      labelLarge: base.textTheme.labelLarge?.merge(
        AppTypeScale.subheadline.copyWith(fontWeight: FontWeight.w600),
      ),
      labelMedium: base.textTheme.labelMedium?.merge(
        AppTypeScale.footnote.copyWith(fontWeight: FontWeight.w600),
      ),
      labelSmall: base.textTheme.labelSmall?.merge(
        AppTypeScale.caption,
      ),
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      // Stated rather than inferred. Flutter derives the status bar style from
      // the app bar's own background, and this one is transparent — so on iOS
      // it guessed from a colour nothing is painted in, and the clock and
      // battery came out dark navy on a dark navy page. What sits behind the
      // bar is the scaffold, so the brightness that matters is the theme's.
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: _darkCanvas,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: _lightCanvas,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      titleTextStyle: base.textTheme.titleLarge?.merge(
        AppTypeScale.title2.copyWith(color: scheme.onSurface),
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
      actionsIconTheme: IconThemeData(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.cardBorder,
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s16,
      ),
      border: const OutlineInputBorder(
        borderRadius: AppRadii.controlBorder,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadii.controlBorder,
        borderSide: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.controlBorder,
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s20,
          vertical: AppSpacing.s12,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.controlBorder,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s20,
          vertical: AppSpacing.s12,
        ),
        side: BorderSide(color: scheme.outlineVariant),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.controlBorder,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.controlBorder,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.controlBorder,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
      highlightElevation: 1,
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.cardBorder,
      ),
      extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.surfaceContainerHighest,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.onPrimary
            : scheme.onSurfaceVariant,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: AppRadii.controlBorder),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: scheme.outlineVariant),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      trackHeight: 5,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.10),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.55),
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // The brand navy in the light theme, where a snack bar is meant to read
      // as a dark slab against the page; a raised surface in the dark theme,
      // where a darker slab would disappear into it.
      backgroundColor:
          dark ? scheme.surfaceContainerHighest : scheme.inverseSurface,
      contentTextStyle: TextStyle(
        color: dark ? scheme.onSurface : scheme.onInverseSurface,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.controlBorder,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.cardBorder,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopBorder,
      ),
    ),
    pageTransitionsTheme: reducedMotionAwarePageTransitions(),
  );
}

/// The one status colour Material 3 does not supply: "this finished".
///
/// `Colors.green` was used for it. Material's green is a mid-light tone: it
/// reads well on a dark surface and measures about 2.7:1 on a light one, so the
/// chip reporting that a transfer had finished was the one status nobody could
/// read in the default theme. These pairs are checked in both themes by
/// `test/contrast_test.dart`, which is the only reason to hard-code a colour at
/// all.
({Color container, Color onContainer}) successColors(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
        ? (
            container: const Color(0xFF05512A),
            onContainer: const Color(0xFFA9EFC3),
          )
        : (
            container: const Color(0xFFC7F0D4),
            onContainer: const Color(0xFF06522A),
          );

/// The largest text scale the rendered keyboard lays keycaps out at.
///
/// Not a cap on the user's setting — the rest of the app scales without limit.
/// A keycap is a fixed-size box by definition, though: past this point the
/// label is wider than the key however the row is divided, so beyond it the
/// label scales down to fit rather than clipping, and the keys grow instead.
/// A clipped key label is worse than a small one, because 'F11' cut to 'F1' is
/// a different key.
const double kKeyCapMaxTextScale = 1.3;

/// [TextScaler] for keycaps: the user's setting, capped.
TextScaler keyCapTextScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: kKeyCapMaxTextScale);

/// How much larger the user has asked text to be, as a plain multiplier.
///
/// [TextScaler] is non-linear on newer platforms, so there is no factor to read
/// off it directly. Sampling it at a representative body size is the supported
/// way to size a *box* that has to hold text, which is the only thing this is
/// for. Never use it to scale a font: pass the scaler itself for that.
double textScaleFactorOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14;
