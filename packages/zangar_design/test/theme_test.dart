import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  test(
    'light and dark themes expose ZangarColors and the right brightness',
    () {
      final l = zangarLightTheme(), d = zangarDarkTheme();
      expect(l.brightness, Brightness.light);
      expect(d.brightness, Brightness.dark);
      expect(l.extension<ZangarColors>()!.background, const Color(0xFFFAF7F2));
      expect(d.extension<ZangarColors>()!.background, const Color(0xFF0D0E13));
      expect(l.colorScheme.primary, const Color(0xFF3730A3));
      expect(d.colorScheme.primary, const Color(0xFFB8C4FF));
    },
  );

  test('headings use Manrope and body Inter, both with an Inter fallback for Kazakh letters and tenge', () {
    final t = zangarLightTheme().textTheme;
    expect(t.titleLarge!.fontFamily, 'Manrope');
    expect(t.titleLarge!.fontFamilyFallback, contains('Inter'));
    expect(t.bodyLarge!.fontFamily, 'Inter');
  });

  test('buttons meet the 48dp minimum touch target and the 12dp radius', () {
    final t = zangarLightTheme();
    final size = t.filledButtonTheme.style!.minimumSize!.resolve({});
    expect(size!.height, greaterThanOrEqualTo(ZSpace.minTarget));
    final shape =
        t.filledButtonTheme.style!.shape!.resolve({}) as RoundedRectangleBorder;
    expect(shape.borderRadius, const BorderRadius.all(Radius.circular(12)));
  });

  test('ZangarColors lerp is continuous at the ends', () {
    final mid = ZangarColors.light.lerp(ZangarColors.dark, 0);
    expect(mid.background, ZangarColors.light.background);
    expect(
      ZangarColors.light.lerp(ZangarColors.dark, 1).background,
      ZangarColors.dark.background,
    );
  });
}
