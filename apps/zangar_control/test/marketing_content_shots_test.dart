import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';
import 'support/shot.dart';

/// Opt-in captures of the content library and the stored agent tasks (test data only; see support/shot.dart).
void main() {
  const wide = Size(1440, 900);
  const tall = Size(1440, 1400);
  const phone = Size(390, 844);
  const task = 'task-00000000-0000-0000-0000-000000000001';
  const list = ['mkt-tab-13'];
  const item = ['mkt-tab-13', 'content-n1'];
  Widget screen(OpsServer s) => Scaffold(body: MarketingScreen(key: UniqueKey(), api: FakeBanners(), center: s.center()));
  Future<void> Function(WidgetTester) steps(List<String> keys) => (t) async {
    await t.pumpAndSettle();
    for (final k in keys) {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
      await t.pumpAndSettle();
    }
  };

  testWidgets('capture marketing content and agent tasks', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, List<String> keys, {OpsServer? server, Size size = wide, ThemeMode mode = ThemeMode.light, String locale = 'ru'}) =>
        captureScreen(t, name, screen(server ?? OpsServer()), logical: size, mode: mode, locale: Locale(locale), settle: steps(keys));
    await shot('content-list', list);
    await shot('content-list-phone-dark', list, size: phone, mode: ThemeMode.dark);
    await shot('content-filters-en', [...list, 'content-filters'], size: tall, locale: 'en');
    await shot('content-empty', list, server: OpsServer()..empty = true);
    await shot('content-error', list, server: OpsServer()..fail['GET /content'] = (503, 'service_unavailable'));
    await shot('content-item', item, size: tall);
    await shot('content-item-scheduled-dark', item, server: OpsServer()..content = contentFixture(status: 'scheduled'), size: tall, mode: ThemeMode.dark);
    await shot('content-item-phone-kk', item, size: phone, locale: 'kk');
    await shot('content-editor', [...list, 'content-create'], size: tall);
    await shot('content-log', [...item, 'content-log-open']);
    await shot('agent-tasks', ['mkt-tab-11', 'agents-part-tasks']);
    await shot('agent-task-review', ['mkt-tab-11', 'agents-part-tasks', task], size: tall);
    await shot('agent-task-approved-phone', ['mkt-tab-11', 'agents-part-tasks', task], server: OpsServer()..reviewStatus = 'APPROVED', size: phone);
    await shot('agent-convert', ['mkt-tab-11', 'agents-part-tasks', task, 'task-convert'], server: OpsServer()..reviewStatus = 'APPROVED', size: tall);
  });
}
