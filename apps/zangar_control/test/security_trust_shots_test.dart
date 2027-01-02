import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';

import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support/trust_fake.dart';

/// Opt-in design captures (ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS) of Security & Trust.
void main() {
  const wide = Size(1440, 900);
  const phone = Size(390, 844);
  const open = ['tab-trust'];
  final shots = <String, (Size, ThemeMode, String, List<String>)>{
    for (final (suffix, size, mode) in [
      ('wide-light', wide, ThemeMode.light),
      ('wide-dark', wide, ThemeMode.dark),
      ('phone-light', phone, ThemeMode.light),
      ('phone-dark', phone, ThemeMode.dark),
    ]) ...{
      'trust-dashboard-$suffix': (size, mode, 'ru', open),
      'trust-events-$suffix': (size, mode, 'ru', [...open, 'trust-tab-events']),
      'trust-incidents-$suffix': (size, mode, 'ru', [...open, 'trust-tab-incidents']),
      'trust-incident-$suffix': (size, mode, 'ru', [...open, 'trust-tab-incidents', 'incident-inc-1']),
      'trust-case-$suffix': (size, mode, 'ru', [...open, 'trust-tab-fraud', 'case-case-1']),
      'trust-rules-$suffix': (size, mode, 'ru', [...open, 'trust-tab-rules']),
      'trust-roles-$suffix': (size, mode, 'ru', [...open, 'trust-tab-roles']),
      'trust-deletions-$suffix': (size, mode, 'ru', [...open, 'trust-tab-deletions']),
    },
    'trust-deletions-phone-kk': (phone, ThemeMode.light, 'kk', [...open, 'trust-tab-deletions']),
    'trust-dashboard-kk': (wide, ThemeMode.light, 'kk', open),
    'trust-events-phone-kk': (phone, ThemeMode.light, 'kk', [...open, 'trust-tab-events']),
    'trust-rule-dialog-phone': (phone, ThemeMode.light, 'ru', [...open, 'trust-tab-rules', 'rule-change-client_booking_burst']),
    'trust-events-filters-phone': (phone, ThemeMode.light, 'ru', [...open, 'trust-tab-events', 'trust-filters-toggle']),
  };
  for (final e in shots.entries) {
    testWidgets('capture ${e.key}', skip: !shotsEnabled, (t) async {
      final (size, mode, lang, steps) = e.value;
      final access = trustAccess();
      await captureScreen(t, e.key, AccessScope(access: access, child: trustShell(access, FakeTrust())), logical: size, mode: mode, locale: Locale(lang), settle: (t) async {
        await access.load();
        await t.pumpAndSettle();
        for (final step in steps) {
          if (step.startsWith('rule-change')) {
            final list = find.descendant(of: find.byKey(const Key('rules-list')), matching: find.byType(Scrollable));
            await t.scrollUntilVisible(find.byKey(Key(step)), 200, scrollable: list.first);
          }
          if (step.startsWith('trust-tab-') || step.startsWith('rule-change')) {
            await t.ensureVisible(find.byKey(Key(step)));
            await t.pumpAndSettle();
          }
          await go(t, step);
        }
      });
    });
  }
}
