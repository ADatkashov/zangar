import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/app.dart';

void main() {
  test('both themes use the fonts bundled with the design package, with Inter as fallback', () {
    for (final theme in [businessLightTheme(), businessDarkTheme()]) {
      for (final style in [theme.textTheme.bodyMedium!, theme.textTheme.titleLarge!, theme.textTheme.labelLarge!]) {
        expect(style.fontFamily, 'packages/zangar_design/Manrope');
        expect(style.fontFamilyFallback, contains('packages/zangar_design/Inter'));
      }
    }
  });
}
