import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  // Manrope has no glyphs for ӘәҒғҚқҢңҰұ and ₸, so a style without the fallback cannot write Kazakh or prices.
  test('every Manrope text style falls back to the bundled Inter', () {
    for (final theme in [zangarLightTheme(bundledFonts: true), zangarDarkTheme(bundledFonts: true)]) {
      final t = theme.textTheme;
      final styles = [
        t.displayLarge, t.displayMedium, t.displaySmall, t.headlineLarge, t.headlineMedium, t.headlineSmall, //
        t.titleLarge, t.titleMedium, t.titleSmall, t.bodyLarge, t.bodyMedium, t.bodySmall, //
        t.labelLarge, t.labelMedium, t.labelSmall, theme.appBarTheme.titleTextStyle,
      ];
      for (final style in styles) {
        expect(style!.fontFamilyFallback, contains('packages/zangar_design/Inter'), reason: style.debugLabel);
      }
    }
  });
}
