import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  test('both themes use the V3.1 family bundled with the design package', () {
    for (final theme in [businessLightTheme(), businessDarkTheme()]) {
      for (final style in [theme.textTheme.bodyMedium!, theme.textTheme.titleLarge!, theme.textTheme.labelLarge!]) {
        expect(style.fontFamily, zV31FontFamily);
      }
    }
  });
}
