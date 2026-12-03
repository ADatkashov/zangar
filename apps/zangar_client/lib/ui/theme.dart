import 'package:material_ui/material_ui.dart';

/// Tokens taken from the Stitch design system "ZANGAR Home Services" (project 16529255032409221974):
/// warm light background, graphite text, deep indigo. Spacing 8/16/24, radius 12, min touch target 48.
class ZColors {
  ZColors._();
  static const background = Color(0xFFFAF7F2);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF2B2D33);
  static const muted = Color(0xFF65655E);
  static const indigo = Color(0xFF3730A3);
  static const outline = Color(0xFFDDD6CA);
  static const skeleton = Color(0xFFEAE6DC);
  static const pendingBg = Color(0xFFFFF1D6);
  static const pendingFg = Color(0xFF7A4A00);
  static const confirmedBg = Color(0xFFDFF3E7);
  static const confirmedFg = Color(0xFF14693A);
  static const dangerBg = Color(0xFFFBE4E8);
  static const dangerFg = Color(0xFF8C2438);
}

class ZSpace {
  ZSpace._();
  static const xs = 4.0, sm = 8.0, md = 16.0, lg = 24.0, xl = 32.0;
  static const radius = 12.0;
  static const minTarget = 48.0;
}

ThemeData zangarTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: ZColors.indigo, brightness: Brightness.light).copyWith(
    primary: ZColors.indigo,
    onPrimary: Colors.white,
    surface: ZColors.surface,
    onSurface: ZColors.ink,
    outline: ZColors.outline,
    error: ZColors.dangerFg,
  );
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(ZSpace.radius)));
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: ZColors.background);
  final text = base.textTheme.apply(bodyColor: ZColors.ink, displayColor: ZColors.ink);
  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.2),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: text.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.4),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ZColors.background,
      foregroundColor: ZColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(ZSpace.minTarget + 4),
        shape: shape,
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(ZSpace.minTarget + 4),
        shape: shape,
        foregroundColor: ZColors.ink,
        side: const BorderSide(color: ZColors.outline),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(ZSpace.minTarget, ZSpace.minTarget), foregroundColor: ZColors.indigo),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ZColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(ZSpace.radius), borderSide: const BorderSide(color: ZColors.outline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(ZSpace.radius), borderSide: const BorderSide(color: ZColors.outline)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(ZSpace.radius), borderSide: const BorderSide(color: ZColors.indigo, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: ZColors.surface,
      indicatorColor: ZColors.indigo.withValues(alpha: 0.12),
      height: 68,
    ),
  );
}
