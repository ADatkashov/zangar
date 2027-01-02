import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';
import 'support/shot.dart';

/// Opt-in captures of the operational Marketing tabs (test data only; ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS).
void main() {
  const wide = Size(1440, 900);
  const tall = Size(1440, 1250);
  const phone = Size(390, 844);
  Widget screen(OpsServer s) => Scaffold(body: MarketingScreen(key: UniqueKey(), api: FakeBanners(), center: s.center()));
  Future<void> Function(WidgetTester) taps(List<String> keys) => (t) async {
    await t.pumpAndSettle();
    for (final k in keys) {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
      await t.pumpAndSettle();
    }
  };

  testWidgets('capture marketing operations', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, List<String> keys, {Size size = wide, ThemeMode mode = ThemeMode.light, String locale = 'ru', bool stopped = false}) =>
        captureScreen(t, name, screen(OpsServer()..stopped = stopped), logical: size, mode: mode, locale: Locale(locale), settle: taps(keys));
    await shot('budget-wide', ['mkt-tab-5'], size: tall);
    await shot('budget-stopped-dark', ['mkt-tab-5'], mode: ThemeMode.dark, stopped: true);
    await shot('budget-phone', ['mkt-tab-5'], size: phone);
    await shot('stop-dialog', ['stop-engage']);
    await shot('limit-form', ['mkt-tab-5', 'budget-set']);
    await shot('gate', ['mkt-tab-3', 'mk-row-c2', 'campaign-gate']);
    await shot('calendar', ['mkt-tab-6']);
    await shot('calendar-phone-kk', ['mkt-tab-6'], size: phone, locale: 'kk');
    await shot('automation', ['mkt-tab-7']);
    await shot('automation-detail', ['mkt-tab-7', 'auto-a1', 'auto-dry'], size: tall);
    await shot('partners', ['mkt-tab-8']);
    await shot('partners-phone-en', ['mkt-tab-8'], size: phone, locale: 'en');
    await shot('lead-card', ['mkt-tab-8', 'lead-l1'], size: tall);
    await shot('funnel-dark', ['mkt-tab-8', 'lead-part-funnel'], mode: ThemeMode.dark);
    await shot('market', ['mkt-tab-9'], size: tall);
    await shot('market-phone-dark', ['mkt-tab-9'], size: phone, mode: ThemeMode.dark);
    await shot('observation-form', ['mkt-tab-9', 'mi-add'], size: tall);
  });
}
