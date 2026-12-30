import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';
import 'support/shot.dart';

/// Opt-in captures of growth analytics, AI agents and providers (test data only; see support/shot.dart).
void main() {
  const wide = Size(1440, 900);
  const tall = Size(1440, 1300);
  const phone = Size(390, 844);
  Widget screen(OpsServer s) => Scaffold(body: MarketingScreen(key: UniqueKey(), api: FakeBanners(), center: s.center()));
  Future<void> Function(WidgetTester) steps(List<String> keys, {String? brief}) => (t) async {
    await t.pumpAndSettle();
    for (final k in keys) {
      if (k == 'brief') {
        await t.enterText(find.byKey(const Key('agent-brief')), brief ?? 'Тестовое задание');
      } else if (k == 'pick') {
        await t.tap(find.textContaining('Meta Ads').last);
      } else {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(k)));
      }
      await t.pumpAndSettle();
    }
  };

  testWidgets('capture marketing growth, agents and providers', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, List<String> keys, {Size size = wide, ThemeMode mode = ThemeMode.light, String locale = 'ru'}) =>
        captureScreen(t, name, screen(OpsServer()), logical: size, mode: mode, locale: Locale(locale), settle: steps(keys));
    await shot('growth-funnels', ['mkt-tab-10'], size: tall);
    await shot('growth-funnels-phone-en', ['mkt-tab-10'], size: phone, locale: 'en');
    await shot('growth-summary-dark', ['mkt-tab-10', 'growth-part-summary'], mode: ThemeMode.dark, size: tall);
    await shot('growth-retention', ['mkt-tab-10', 'growth-part-retention']);
    await shot('growth-revenue-kk', ['mkt-tab-10', 'growth-part-revenue'], locale: 'kk', size: tall);
    await shot('growth-supply', ['mkt-tab-10', 'growth-part-supply']);
    await shot('agents', ['mkt-tab-11']);
    await shot('agent-result', ['mkt-tab-11', 'agent-copywriter', 'brief', 'agent-submit'], size: tall);
    await shot('providers', ['mkt-tab-12']);
    await shot('providers-phone-dark', ['mkt-tab-12'], size: phone, mode: ThemeMode.dark);
    await shot('provider-dry-run', ['mkt-tab-12', 'dry-meta', 'dry-campaign', 'pick', 'dry-run'], size: tall);
  });
}
