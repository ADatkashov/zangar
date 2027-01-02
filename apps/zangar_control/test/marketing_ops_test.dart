import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';

const _all = ['MARKETING_READ', 'MARKETING_WRITE', 'MARKETING_APPROVE', 'MARKETING_BUDGET', 'MARKETING_SPEND_CONFIRM', 'PARTNER_LEADS'];

Future<void> _pump(WidgetTester t, OpsServer server, {List<String> perms = _all, Size size = const Size(1200, 2000), String lang = 'ru'}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final access = ControlAccess()..me = (subject: 'op', role: 'test', bootstrap: false, permissions: perms.toSet());
  await t.pumpWidget(AccessScope(
    access: access,
    child: MaterialApp(
      theme: zangarLightTheme(),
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

int _count(OpsServer s, String call) => s.calls.where((c) => c == call).length;

void main() {
  group('permissions', () {
    testWidgets('no marketing permission: no operational tabs, no stop bar', (t) async {
      final server = OpsServer();
      await _pump(t, server, perms: const []);
      for (var i = 5; i <= 9; i++) {
        expect(find.byKey(Key('mkt-tab-$i')), findsNothing);
      }
      expect(find.byKey(const Key('stop-bar')), findsNothing);
      expect(server.calls, isNot(contains('GET /emergency-stop')));
    });

    testWidgets('read only: tabs without partners, no write controls', (t) async {
      final server = OpsServer();
      await _pump(t, server, perms: const ['MARKETING_READ']);
      expect(find.byKey(const Key('mkt-tab-8')), findsNothing);
      expect(find.byKey(const Key('stop-bar')), findsNothing, reason: 'off: the switch is on the budget tab only');
      await _tap(t, 'mkt-tab-5');
      expect(find.byKey(const Key('stop-bar')), findsOneWidget);
      expect(find.byKey(const Key('stop-engage')), findsNothing);
      await _tap(t, 'mkt-tab-5');
      expect(find.byKey(const Key('budget-line-global-')), findsOneWidget);
      expect(find.byKey(const Key('budget-set')), findsNothing);
      expect(find.byKey(const Key('budget-spend')), findsNothing);
      expect(find.byKey(const Key('spend-correct-1')), findsNothing);
      await _tap(t, 'mkt-tab-7');
      expect(find.byKey(const Key('auto-stop-all')), findsNothing);
      await _tap(t, 'auto-a1');
      for (final k in ['auto-dry', 'auto-publish', 'auto-enable', 'auto-disable']) {
        expect(find.byKey(Key(k)), findsNothing);
      }
    });

    testWidgets('partner leads only for PARTNER_LEADS', (t) async {
      await _pump(t, OpsServer(), perms: const ['PARTNER_LEADS']);
      expect(find.byKey(const Key('mkt-tab-8')), findsOneWidget);
      expect(find.byKey(const Key('mkt-tab-5')), findsNothing);
    });
  });

  group('emergency stop', () {
    testWidgets('needs a confirmation with a reason; cancel changes nothing', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-5');
      await _tap(t, 'stop-engage');
      expect(t.widget<FilledButton>(find.byKey(const Key('ops-confirm'))).onPressed, isNull);
      await _tap(t, 'ops-cancel');
      expect(server.calls, isNot(contains('POST /emergency-stop/engage')));
    });

    testWidgets('engage sends the reason once, shows the stopped state; release needs spend confirm', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      await _tap(t, 'mkt-tab-5');
      await _tap(t, 'stop-engage');
      await t.enterText(find.byKey(const Key('ops-reason')), ' причина ');
      await t.pump();
      await _tap(t, 'ops-confirm');
      expect(_count(server, 'POST /emergency-stop/engage'), 1);
      expect(server.bodies['POST /emergency-stop/engage'], {'reason': 'причина'});
      expect(find.text('АВАРИЙНАЯ ОСТАНОВКА МАРКЕТИНГА ВКЛЮЧЕНА'), findsOneWidget);
      expect(find.byKey(const Key('stop-engage')), findsNothing);
      expect(find.byKey(const Key('stop-release')), findsOneWidget);
      expect(find.textContaining('паузу кампаний: 1'), findsOneWidget);
    });

    testWidgets('without MARKETING_SPEND_CONFIRM an engaged stop cannot be released', (t) async {
      final server = OpsServer()..stopped = true;
      await _pump(t, server, perms: const ['MARKETING_READ', 'MARKETING_BUDGET']);
      expect(find.byKey(const Key('stop-release')), findsNothing);
      expect(find.byKey(const Key('stop-engage')), findsNothing);
    });

    testWidgets('a refused engage keeps the released state and reports why', (t) async {
      final server = OpsServer()..fail['POST /emergency-stop/engage'] = (403, 'forbidden');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-5');
      await _tap(t, 'stop-engage');
      await t.enterText(find.byKey(const Key('ops-reason')), 'x');
      await t.pump();
      await _tap(t, 'ops-confirm');
      expect(find.byKey(const Key('stop-engage')), findsOneWidget);
      expect(find.text('Недостаточно прав для этого действия'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('offline is told apart from a server error and retries', (t) async {
      final server = OpsServer();
      await _pump(t, server);
      server.offline = http.ClientException('down');
      await _tap(t, 'mkt-tab-5');
      expect(find.byKey(const Key('budget-offline')), findsOneWidget);
      server.offline = null;
      await t.tap(find.text('Повторить').last);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('budget-line-global-')), findsOneWidget);
    });

    testWidgets('server error and forbidden', (t) async {
      final server = OpsServer()
        ..fail['GET /automations'] = (500, 'boom')
        ..fail['GET /market/observations'] = (403, 'forbidden');
      await _pump(t, server);
      await _tap(t, 'mkt-tab-7');
      expect(find.byKey(const Key('auto-error')), findsOneWidget);
      await _tap(t, 'mkt-tab-9');
      expect(find.byKey(const Key('mi-forbidden')), findsOneWidget);
    });

    testWidgets('empty answers show empty states, no invented rows', (t) async {
      final server = OpsServer()..empty = true;
      await _pump(t, server);
      await _tap(t, 'mkt-tab-5');
      expect(find.byKey(const Key('spend-empty')), findsOneWidget);
      await _tap(t, 'mkt-tab-6');
      expect(find.byKey(const Key('cal-empty')), findsOneWidget);
      await _tap(t, 'mkt-tab-7');
      expect(find.byKey(const Key('auto-empty')), findsOneWidget);
      await _tap(t, 'mkt-tab-8');
      expect(find.byKey(const Key('lead-empty')), findsOneWidget);
      await _tap(t, 'mkt-tab-9');
      expect(find.byKey(const Key('mi-empty')), findsOneWidget);
    });
  });

  testWidgets('budget: alert, and a refused limit stays on the form', (t) async {
    final server = OpsServer()..fail['PUT /budgets'] = (422, 'invalid_budget');
    await _pump(t, server);
    await _tap(t, 'mkt-tab-5');
    expect(find.byKey(const Key('budget-alert-channel-meta_ads')), findsOneWidget);
    await _tap(t, 'budget-set');
    await t.enterText(find.byKey(const Key('limit-amount')), '1000');
    await _tap(t, 'ops-submit');
    expect(server.bodies['PUT /budgets'], containsPair('amountTenge', 1000));
    expect(find.byKey(const Key('ops-form-error')), findsOneWidget);
  });

  testWidgets('spend gate: blockers listed, confirmation of the campaign budget after a dialog', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-3');
    await _tap(t, 'mk-row-c2');
    await _tap(t, 'campaign-gate');
    expect(find.byKey(const Key('gate-blocker-spend_not_confirmed')), findsOneWidget);
    await _tap(t, 'gate-confirm');
    expect(server.calls, isNot(contains('POST /campaigns/c2/spend-confirmation')));
    await _tap(t, 'ops-confirm');
    expect(server.bodies['POST /campaigns/c2/spend-confirmation'], {'amountTenge': 200000});
  });

  testWidgets('automations: dry run hides small counts; stop-all confirms; dead letters and tasks act', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-7');
    await _tap(t, 'auto-a1');
    await _tap(t, 'auto-dry');
    expect(find.textContaining('< 10'), findsNWidgets(3));
    await _tap(t, 'auto-publish');
    await _tap(t, 'ops-confirm');
    expect(server.calls, contains('POST /automations/a1/publish'));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await _tap(t, 'auto-stop-all');
    await _tap(t, 'ops-confirm');
    expect(server.calls, contains('POST /automations/stop-all'));
    expect(find.byKey(const Key('auto-stopped')), findsOneWidget);
    await _tap(t, 'auto-part-dead');
    await _tap(t, 'dead-requeue-j1');
    await _tap(t, 'ops-confirm');
    expect(server.calls, contains('POST /automations/dead-letters/j1/requeue'));
    await _tap(t, 'auto-part-tasks');
    await _tap(t, 'task-done-t1');
    expect(server.bodies['POST /automations/tasks/t1/close'], {'status': 'done'});
  });

  testWidgets('partner lead: card, stage with lost reason, contact log, erase, funnel', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-8');
    expect(find.byKey(const Key('lead-policy')), findsOneWidget);
    await _tap(t, 'lead-l1');
    expect(find.textContaining('+7 000 000 00 00'), findsOneWidget);
    await _tap(t, 'card-stage-change');
    await _tap(t, 'stage-to');
    await t.tap(find.text('Потерян').last);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('ops-confirm'))).onPressed, isNull);
    await _tap(t, 'stage-reason');
    await t.tap(find.text('Нет ответа').last);
    await t.pumpAndSettle();
    await _tap(t, 'ops-confirm');
    expect(server.bodies['POST /partner-leads/l1/stage'], {'stage': 'LOST', 'lostReason': 'no_response'});
    await _tap(t, 'card-contact');
    await _tap(t, 'contact-channel');
    await t.tap(find.text('Встреча').last);
    await t.pumpAndSettle();
    await _tap(t, 'contact-outcome');
    await t.tap(find.text('Дозвонились').last);
    await t.pumpAndSettle();
    await _tap(t, 'ops-confirm');
    expect(server.bodies['POST /partner-leads/l1/contacts'], {'channel': 'meeting', 'outcome': 'reached'});
    await _tap(t, 'card-erase');
    expect(server.calls, isNot(contains('POST /partner-leads/l1/erase')));
    await _tap(t, 'ops-confirm');
    expect(server.calls, contains('POST /partner-leads/l1/erase'));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await _tap(t, 'lead-part-funnel');
    expect(find.text('75.0%'), findsOneWidget);
  });

  testWidgets('partner create validates phone or e-mail and posts the filled fields', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-8');
    await _tap(t, 'lead-create');
    await _tap(t, 'lead-city');
    await _tap(t, 'lead-city-option-test-city');
    await t.enterText(find.byKey(const Key('lead-organisationName')), 'Тест');
    await t.enterText(find.byKey(const Key('lead-contactName')), 'Контакт');
    await t.enterText(find.byKey(const Key('lead-consentNote')), 'заявка');
    await _tap(t, 'ops-submit');
    expect(server.calls, isNot(contains('POST /partner-leads')));
    await t.enterText(find.byKey(const Key('lead-contactEmail')), 'a@example.invalid');
    await _tap(t, 'ops-submit');
    expect(server.bodies['POST /partner-leads'], containsPair('contactEmail', 'a@example.invalid'));
    expect(server.bodies['POST /partner-leads'], isNot(contains('contactPhone')));
  });

  testWidgets('market: kinds are distinct; a confirmed fact needs source and date', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-9');
    expect(find.text('Подтверждённый факт'), findsWidgets);
    expect(find.text('Не подтверждённый факт'), findsNWidgets(2));
    expect(find.text('https://example.invalid/tariff'), findsOneWidget);
    expect(find.textContaining('2026-12-10'), findsOneWidget);
    await _tap(t, 'mi-add');
    await _tap(t, 'obs-kind');
    await t.tap(find.text('Подтверждённый факт').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('obs-title')), 'з');
    await t.enterText(find.byKey(const Key('obs-body')), 'т');
    await _tap(t, 'ops-submit');
    expect(server.calls, isNot(contains('POST /market/observations')));
    await t.enterText(find.byKey(const Key('obs-source')), 'https://example.invalid/a');
    await t.enterText(find.byKey(const Key('obs-date')), '2026-12-01');
    await _tap(t, 'ops-submit');
    expect(server.bodies['POST /market/observations'], allOf(containsPair('kind', 'confirmed_fact'), containsPair('origin', 'manual')));
  });

  testWidgets('narrow phone in Kazakh and English: every tab renders without overflow', (t) async {
    for (final lang in ['kk', 'en']) {
      await _pump(t, OpsServer()..stopped = lang == 'en', size: const Size(360, 780), lang: lang);
      for (var i = 5; i <= 9; i++) {
        await _tap(t, 'mkt-tab-$i');
        expect(t.takeException(), isNull, reason: '$lang tab $i');
        expect(find.textContaining('mo.'), findsNothing, reason: '$lang tab $i');
      }
      await t.pumpWidget(const SizedBox());
    }
  });
}
