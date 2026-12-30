import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart';

/// The app's colours and tokens.json (theme.pro) must not drift apart.
void main() {
  test('pro theme matches its design tokens', () {
    List<Color> app(ThemeData theme) {
      final z = theme.extension<ZangarColors>()!;
      return [z.background, z.card, z.ink, z.muted, z.outline, z.skeleton, z.primary, z.onPrimary, z.primaryContainer, z.onPrimaryContainer, z.confirmed.fg, z.confirmed.bg, z.neutral.fg, z.neutral.bg];
    }

    expect(app(proLightTheme()), [ZTokenProLight.background, ZTokenProLight.card, ZTokenProLight.ink, ZTokenProLight.muted, ZTokenProLight.outline, ZTokenProLight.skeleton, ZTokenProLight.primary, ZTokenProLight.onPrimary, ZTokenProLight.primaryContainer, ZTokenProLight.onPrimaryContainer, ZTokenProLight.confirmedFg, ZTokenProLight.confirmedBg, ZTokenProLight.neutralFg, ZTokenProLight.neutralBg]);

    expect(app(proDarkTheme()), [ZTokenProDark.background, ZTokenProDark.card, ZTokenProDark.ink, ZTokenProDark.muted, ZTokenProDark.outline, ZTokenProDark.skeleton, ZTokenProDark.primary, ZTokenProDark.onPrimary, ZTokenProDark.primaryContainer, ZTokenProDark.onPrimaryContainer, ZTokenProDark.confirmedFg, ZTokenProDark.confirmedBg, ZTokenProDark.neutralFg, ZTokenProDark.neutralBg]);
  });
}
