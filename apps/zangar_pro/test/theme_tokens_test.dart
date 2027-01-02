import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart';

/// Pro wears the V3.1 work theme: the shared colour roles its widgets read come from the V3.1 work tokens.
void main() {
  test('pro theme is the V3.1 work theme', () {
    for (final (theme, v) in [(proLightTheme(), ZV31.workLight), (proDarkTheme(), ZV31.workDark)]) {
      final z = theme.extension<ZangarColors>()!;
      expect(theme.extension<ZV31>(), v);
      expect(theme.textTheme.bodyMedium?.fontFamily, zV31FontFamily);
      expect(
        [z.background, z.card, z.ink, z.muted, z.outline, z.primary, z.onPrimary, z.primaryContainer, z.danger],
        [v.bg, v.surface, v.ink, v.inkMuted, v.divider, v.primary, v.onPrimary, v.primarySoft, v.dangerFg],
      );
    }
  });
}
