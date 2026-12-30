import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_business/app.dart';

/// The app's colours and tokens.json (theme.business) must not drift apart.
void main() {
  test('business theme matches its design tokens', () {
    List<Color> app(ThemeData theme) {
      final z = theme.extension<ZangarColors>()!;
      return [z.background, z.card, z.ink, z.muted, z.outline, z.skeleton, z.primary, z.onPrimary, z.primaryContainer, z.onPrimaryContainer, z.confirmed.fg, z.confirmed.bg, z.neutral.fg, z.neutral.bg];
    }

    expect(app(businessLightTheme()), [ZTokenBusinessLight.background, ZTokenBusinessLight.card, ZTokenBusinessLight.ink, ZTokenBusinessLight.muted, ZTokenBusinessLight.outline, ZTokenBusinessLight.skeleton, ZTokenBusinessLight.primary, ZTokenBusinessLight.onPrimary, ZTokenBusinessLight.primaryContainer, ZTokenBusinessLight.onPrimaryContainer, ZTokenBusinessLight.confirmedFg, ZTokenBusinessLight.confirmedBg, ZTokenBusinessLight.neutralFg, ZTokenBusinessLight.neutralBg]);

    expect(app(businessDarkTheme()), [ZTokenBusinessDark.background, ZTokenBusinessDark.card, ZTokenBusinessDark.ink, ZTokenBusinessDark.muted, ZTokenBusinessDark.outline, ZTokenBusinessDark.skeleton, ZTokenBusinessDark.primary, ZTokenBusinessDark.onPrimary, ZTokenBusinessDark.primaryContainer, ZTokenBusinessDark.onPrimaryContainer, ZTokenBusinessDark.confirmedFg, ZTokenBusinessDark.confirmedBg, ZTokenBusinessDark.neutralFg, ZTokenBusinessDark.neutralBg]);
  });
}
