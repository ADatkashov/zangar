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

    List<Color> tokens(ZV31 v) => [v.bg, v.surface, v.ink, v.inkMuted, v.divider, v.surfaceAlt, v.primary, v.onPrimary, v.primarySoft, v.onPrimarySoft, v.onPrimarySoft, v.primarySoft, v.inkMuted, v.surfaceAlt];

    for (final theme in [businessLightTheme(), businessDarkTheme()]) {
      expect(app(theme), tokens(zangarV31Theme(ZV31Family.work, theme.brightness).extension<ZV31>()!));
    }
  });
}
