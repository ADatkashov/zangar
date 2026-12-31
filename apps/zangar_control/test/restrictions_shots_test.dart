import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/restrictions/restrictions_screen.dart';

import 'support/restrictions_fake.dart';
import 'support/shot.dart';

/// Opt-in design captures (ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS) of restrictions and appeals.
void main() {
  const wide = Size(1440, 900);
  const phone = Size(390, 844);
  for (final (name, size, mode, lang, step, empty) in [
    ('list-wide', wide, ThemeMode.light, 'ru', null, false),
    ('list-phone', phone, ThemeMode.light, 'ru', null, false),
    ('list-phone-dark-kk', phone, ThemeMode.dark, 'kk', null, false),
    ('decision-phone', phone, ThemeMode.light, 'ru', 'appeal-accept-r1', false),
    ('empty-wide-en', wide, ThemeMode.light, 'en', null, true),
  ]) {
    testWidgets('capture restrictions-$name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'restrictions-$name',
          Scaffold(body: RestrictionsScreen(api: FakeRestrictions(empty ? [] : null), kinds: const ['client', 'specialist'])),
          logical: size, mode: mode, locale: Locale(lang), settle: (t) async {
        await t.pumpAndSettle();
        if (step != null) {
          await t.ensureVisible(find.byKey(Key(step)));
          await t.tap(find.byKey(Key(step)));
          await t.pumpAndSettle();
        }
      });
    });
  }
}
