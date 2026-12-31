import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Manrope for headings, Inter for body. Manrope has no Kazakh-specific Cyrillic letters and no tenge sign,
/// so Inter is always the fallback (verified with fontTools: Inter covers әғқңөұүһі and ₸).
const _headline = 'Manrope';
const _body = 'Inter';
const _fallback = <String>['Inter'];

/// Family names of the fonts bundled in THIS package. Flutter registers package fonts under `packages/<package>/<family>`, so the plain
/// `Manrope`/`Inter` names above only resolve in an app that declares the fonts itself; without that the platform default font
/// (Roboto) is rendered. Apps that rely on the bundled fonts pass `bundledFonts: true`.
const _pkgManrope = 'packages/zangar_design/Manrope';
const _pkgFallback = <String>['packages/zangar_design/Inter'];

/// [bundledFonts] (default false: unchanged for existing apps) resolves Manrope (all text) and Inter (Kazakh letters, tenge sign
/// fallback) from this package, so every Material text style renders in the brand typeface instead of the platform default.
ThemeData zangarLightTheme({bool bundledFonts = false}) => _build(ZangarColors.light, Brightness.light, bundledFonts);
ThemeData zangarDarkTheme({bool bundledFonts = false}) => _build(ZangarColors.dark, Brightness.dark, bundledFonts);

ThemeData _build(ZangarColors z, Brightness brightness, bool bundledFonts) {
  final headline = bundledFonts ? _pkgManrope : _headline;
  final bodyFamily = bundledFonts ? _pkgManrope : _body;
  final fallback = bundledFonts ? _pkgFallback : _fallback;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ZangarColors.light.primary,
        brightness: brightness,
      ).copyWith(
        primary: z.primary,
        onPrimary: z.onPrimary,
        primaryContainer: z.primaryContainer,
        onPrimaryContainer: z.onPrimaryContainer,
        surface: z.card,
        onSurface: z.ink,
        onSurfaceVariant: z.muted,
        outline: z.outline,
        error: z.danger,
        onError: z.onDanger,
      );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(ZSpace.radius)),
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: z.background,
  );
  TextStyle? head(TextStyle? s, FontWeight w) => s?.copyWith(
    fontFamily: headline,
    fontFamilyFallback: fallback,
    fontWeight: w,
    color: z.ink,
  );
  // Manrope lacks ӘҒҚҢҰ and ₸: every style needs the Inter fallback, not only the ones restyled below.
  final body = base.textTheme.apply(
    fontFamily: bodyFamily,
    fontFamilyFallback: fallback,
    bodyColor: z.ink,
    displayColor: z.ink,
  );
  final text = body.copyWith(
    displaySmall: head(body.displaySmall, FontWeight.w800),
    headlineMedium: head(
      body.headlineMedium,
      FontWeight.w800,
    )?.copyWith(height: 1.25),
    headlineSmall: head(
      body.headlineSmall,
      FontWeight.w700,
    )?.copyWith(height: 1.3),
    titleLarge: head(
      body.titleLarge,
      FontWeight.w700,
    )?.copyWith(fontSize: 24, height: 32 / 24),
    titleMedium: head(
      body.titleMedium,
      FontWeight.w700,
    )?.copyWith(fontSize: 18, height: 24 / 18),
    bodyLarge: body.bodyLarge?.copyWith(
      fontSize: 16,
      height: 24 / 16,
      fontFamilyFallback: fallback,
    ),
    bodyMedium: body.bodyMedium?.copyWith(
      fontSize: 14,
      height: 20 / 14,
      fontFamilyFallback: fallback,
    ),
    bodySmall: body.bodySmall?.copyWith(
      fontSize: 13,
      height: 18 / 13,
      color: z.muted,
      fontFamilyFallback: fallback,
    ),
    labelLarge: body.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      fontFamilyFallback: fallback,
    ),
  );
  return base.copyWith(
    textTheme: text,
    extensions: [z],
    appBarTheme: AppBarTheme(
      backgroundColor: z.background,
      foregroundColor: z.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: z.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        side: BorderSide(color: z.outline),
      ),
    ),
    dividerTheme: DividerThemeData(color: z.outline, space: 1, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(ZSpace.minTarget + 4),
        shape: shape,
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(ZSpace.minTarget + 4),
        shape: shape,
        foregroundColor: z.ink,
        side: BorderSide(color: z.outline),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(ZSpace.minTarget, ZSpace.minTarget),
        foregroundColor: z.primary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: z.card,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: ZSpace.md,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        borderSide: BorderSide(color: z.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        borderSide: BorderSide(color: z.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        borderSide: BorderSide(color: z.primary, width: 2),
      ),
      hintStyle: TextStyle(color: z.muted),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: z.card,
      indicatorColor: z.primaryContainer,
      height: 68,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: z.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ZSpace.sheetRadius),
        ),
      ),
    ),
  );
}
