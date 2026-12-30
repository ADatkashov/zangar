import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';

Future<void> _pump(WidgetTester t, OpsServer server, {List<String> perms = const ['MARKETING_READ', 'MARKETING_WRITE'], Size size = const Size(1600, 2400), String lang = 'ru', double text = 1, ThemeData? theme}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final access = ControlAccess()..me = (subject: 'op', role: 'test', bootstrap: false, permissions: perms.toSet());
  await t.pumpWidget(AccessScope(
    access: access,
    child: MaterialApp(
      theme: theme ?? zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MarketingScreen(api: FakeBanners(), center: server.center()),
    ),
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder _key(String k) => find.byKey(Key(k));

void main() {
  testWidgets('no marketing read: no analytics, agents or providers tabs', (t) async {
    final server = OpsServer();
    await _pump(t, server, perms: const []);
    for (var i = 10; i <= 12; i++) {
      expect(_key('mkt-tab-$i'), findsNothing);
    }
  });

  group('growth analytics', () {
    testWidgets('every report shows server figures; withheld and unavailable stay marked', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-10');
      expect(_key('funnel-client_orders-order_created'), findsOneWidget);
      expect(find.descendant(of: _key('funnel-client_orders-order_paid'), matching: find.text('скрыто')), findsNWidgets(2));
      expect(find.text('Приложения не присылали этих событий за период.'), findsOneWidget);
      expect(_key('growth-unavailable-app_open'), findsOneWidget);
      await _tap(t, 'growth-part-summary');
      expect(_key('growth-kpi-customers'), findsOneWidget);
      expect(find.descendant(of: _key('growth-kpi-ctr'), matching: find.text('нет данных')), findsOneWidget);
      expect(find.textContaining('Server reason'), findsOneWidget);
      await _tap(t, 'growth-part-retention');
      expect(_key('growth-cohorts'), findsOneWidget);
      expect(find.text('8 · 40.0%'), findsOneWidget);
      await _tap(t, 'growth-part-revenue');
      expect(find.descendant(of: _key('growth-completed'), matching: find.text('скрыто')), findsOneWidget);
      await _tap(t, 'growth-part-supply');
      expect(find.text('4.44'), findsOneWidget);
      expect(server.calls.where((c) => c.startsWith('GET /analytics/')).length, greaterThanOrEqualTo(6));
    });

    testWidgets('city and period filters reload the report', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-10');
      final before = server.calls.where((c) => c == 'GET /analytics/funnels').length;
      await _tap(t, 'growth-city-test-city');
      await _tap(t, 'growth-days-90');
      expect(server.calls.where((c) => c == 'GET /analytics/funnels').length, before + 2);
    });

    testWidgets('empty, forbidden and offline states', (t) async {
      final server = OpsServer()..empty = true;
      await _pump(t, server);
      await _tap(t, 'mkt-tab-10');
      await _tap(t, 'growth-part-retention');
      expect(_key('growth-empty'), findsOneWidget);
      server.fail['GET /analytics/revenue'] = (403, 'forbidden');
      await _tap(t, 'growth-part-revenue');
      expect(_key('growth-forbidden'), findsOneWidget);
      server.offline = Exception('offline');
      await _tap(t, 'growth-part-supply');
      expect(_key('growth-offline'), findsOneWidget);
    });
  });

  group('AI agents', () {
    testWidgets('submit a draft-only task, read it again, result is labelled mock', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agent-copywriter');
      expect(t.widget<FilledButton>(_key('agent-submit')).onPressed, isNull);
      await t.enterText(_key('agent-brief'), '  тестовое задание  ');
      await t.pumpAndSettle();
      await _tap(t, 'agent-submit');
      expect(server.bodies['POST /ai/agents/copywriter/tasks'], {'action': 'copy_draft', 'brief': 'тестовое задание'});
      expect(_key('agent-mock'), findsOneWidget);
      expect(find.text('Тестовый черновик от мока'), findsOneWidget);
      await _tap(t, 'agent-reload');
      expect(server.calls, contains('GET /ai/agent-tasks/00000000-0000-0000-0000-000000000001'));
    });

    testWidgets('server refusal is shown; read-only operator has no submit', (t) async {
      final server = OpsServer()..fail['POST /ai/agents/copywriter/tasks'] = (404, 'feature_disabled');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agent-copywriter');
      await t.enterText(_key('agent-brief'), 'x');
      await t.pumpAndSettle();
      await _tap(t, 'agent-submit');
      expect(find.text('Функция выключена флагом'), findsOneWidget);
      expect(_key('agent-task'), findsNothing);

      await t.pumpWidget(const SizedBox());
      await _pump(t, OpsServer(), perms: const ['MARKETING_READ']);
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'agent-copywriter');
      expect(_key('agent-submit'), findsNothing);
      expect(_key('agent-brief'), findsNothing);
    });

    testWidgets('open a task by id; unknown id is explained', (t) async {
      final server = OpsServer()..fail['GET /ai/agent-tasks/nope'] = (404, 'agent_task_not_found');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-11');
      await t.enterText(_key('agents-task-id'), 'nope');
      await _tap(t, 'agents-task-open');
      expect(_key('agent-task-error'), findsOneWidget);
      expect(find.textContaining('Задача не найдена'), findsOneWidget);
    });
  });

  group('providers', () {
    testWidgets('statuses; message and ad dry runs with mock labels', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-12');
      expect(find.text('Не подключён'), findsOneWidget);
      await _tap(t, 'dry-email');
      await _tap(t, 'dry-run');
      expect(server.bodies['POST /providers/email/dry-run'], isEmpty);
      expect(_key('dry-mock'), findsOneWidget);
      expect(find.text('Канал готов к отправке'), findsOneWidget);
      Navigator.of(t.element(_key('dry-run'))).pop();
      await t.pumpAndSettle();
      await _tap(t, 'dry-meta');
      expect(t.widget<FilledButton>(_key('dry-run')).onPressed, isNull);
      await _tap(t, 'dry-campaign');
      await t.tap(find.textContaining('Meta Ads').last);
      await t.pumpAndSettle();
      await _tap(t, 'dry-run');
      expect((server.bodies['POST /providers/meta/dry-run']! as Map).keys, ['campaignId']);
      expect(find.text('Запуск был бы заблокирован'), findsOneWidget);
      expect(find.textContaining('Платная реклама выключена'), findsOneWidget);
      expect(_key('dry-sample'), findsOneWidget);
    });

    testWidgets('read-only operator cannot dry run', (t) async {
      await _pump(t, OpsServer(), perms: const ['MARKETING_READ']);
      await _tap(t, 'mkt-tab-12');
      expect(_key('provider-meta'), findsOneWidget);
      expect(_key('dry-meta'), findsNothing);
    });
  });

  testWidgets('phone, 200% text, three languages, dark: no overflow', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      await _pump(t, OpsServer(), size: const Size(360, 700), lang: lang, text: 2, theme: zangarDarkTheme());
      await _tap(t, 'mkt-tab-10');
      for (final part in ['summary', 'retention', 'revenue', 'supply']) {
        await _tap(t, 'growth-part-$part');
      }
      await _tap(t, 'mkt-tab-11');
      await _tap(t, 'mkt-tab-12');
      expect(t.takeException(), isNull, reason: lang);
      await t.pumpWidget(const SizedBox());
    }
  });
}
