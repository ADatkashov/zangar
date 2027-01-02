import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'support/ops_server.dart';

const _all = ['MARKETING_READ', 'MARKETING_WRITE', 'MARKETING_APPROVE', 'ADMINS_MANAGE'];

Future<void> _pump(WidgetTester t, OpsServer server, {List<String> perms = _all, Size size = const Size(1800, 3200), String lang = 'ru', double text = 1, ThemeData? theme}) async {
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

Finder _key(String k) => find.byKey(Key(k));

Future<void> _tap(WidgetTester t, String key) async {
  final f = _key(key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _enter(WidgetTester t, String key, String text) async {
  await t.ensureVisible(_key(key));
  await t.enterText(_key(key), text);
  await t.pumpAndSettle();
}

/// Picks one item of a dropdown by its visible label.
Future<void> _select(WidgetTester t, String key, String label) async {
  await _tap(t, key);
  await t.tap(find.text(label).last);
  await t.pumpAndSettle();
}

Future<void> _pick(WidgetTester t, String field, String code, {bool multi = true}) async {
  await _tap(t, field);
  await _tap(t, '$field-option-$code');
  if (multi) await _tap(t, '$field-done');
}

void main() {
  testWidgets('read only: no create controls and no write calls', (t) async {
    final server = OpsServer();
    await _pump(t, server, perms: const ['MARKETING_READ']);
    await _tap(t, 'mkt-tab-3');
    expect(_key('mkt-create-campaign'), findsNothing);
    await _tap(t, 'mkt-tab-14');
    expect(_key('segment-create'), findsNothing);
    await _tap(t, 'mkt-tab-7');
    expect(_key('auto-create'), findsNothing);
    await _tap(t, 'mkt-tab-12');
    expect(_key('integration-ads-meta_ads'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(_key('flag-marketing.deep_links'), findsOneWidget);
    await _tap(t, 'mkt-tab-15');
    expect(_key('link-test-link'), findsOneWidget);
    expect(_key('link-create'), findsNothing);
    expect(_key('link-off-test-link'), findsNothing);
    await _tap(t, 'mkt-tab-17');
    expect(_key('ai-edit'), findsNothing);
    expect(server.calls.where((c) => !c.startsWith('GET ')), isEmpty);
  });

  testWidgets('segment for specialists is previewed and created', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-14');
    await _tap(t, 'segment-create');
    await _select(t, 'segment-audience', 'Специалисты (Pro)');
    await _enter(t, 'segment-name', 'Тест');
    await _tap(t, 'cond-add');
    await _enter(t, 'cond-value-0', '2');
    await _tap(t, 'segment-preview');
    expect(server.bodies['POST /segments/preview'], {'audience': 'PRO', 'rule': {'all': [{'field': 'orders_completed', 'op': 'eq', 'value': 2}]}});
    await _tap(t, 'ops-submit');
    expect(server.bodies['POST /segments'], containsPair('audience', 'PRO'));
    expect(server.bodies['POST /segments'], containsPair('name', 'Тест'));
  });

  testWidgets('push campaign for companies: pickers, creative and period go into the request', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-3');
    await _tap(t, 'mkt-create-campaign');
    await _enter(t, 'campaign-name', 'Тест');
    await _select(t, 'campaign-recipients', 'Бизнес');
    await _enter(t, 'creative-title-ru', 'Заголовок');
    await _pick(t, 'campaign-services', 'home-services');
    await _pick(t, 'campaign-cities', 'test-city');
    await _tap(t, 'ops-submit');
    final body = server.bodies['POST /campaigns']! as Map<String, dynamic>;
    expect(body['audience'], {'recipients': 'BUSINESS'});
    expect(body['creative'], {'title': {'ru': 'Заголовок'}});
    expect(body['services'], ['home-services']);
    expect(body['cities'], ['test-city']);
    expect(body['startsAt'], isNull);
  });

  testWidgets('campaign detail: only the steps the state allows; schedule confirms; refusal stays visible', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-3');
    await _tap(t, 'mk-row-c2');
    expect(_key('campaign-schedule'), findsOneWidget);
    for (final k in ['launch', 'pause', 'resume', 'approve', 'submit']) {
      expect(_key('campaign-$k'), findsNothing, reason: k);
    }
    expect(find.textContaining('Последний день: 20.01.2027'), findsOneWidget);
    server.fail['POST /campaigns/c2/actions/schedule'] = (422, 'period_required');
    await _tap(t, 'campaign-schedule');
    expect(server.calls, isNot(contains('POST /campaigns/c2/actions/schedule')));
    await _tap(t, 'ops-confirm');
    expect(find.text('Сначала задайте период'), findsOneWidget);
    server.campaign = campaignFixture(approval: 'pending');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await _tap(t, 'mk-row-c2');
    await _tap(t, 'campaign-approve');
    await _tap(t, 'ops-confirm');
    expect(server.calls, contains('POST /campaigns/c2/approve'));
  });

  testWidgets('editing a draft keeps the period and what the form does not show', (t) async {
    final server = OpsServer()..campaign = {...campaignFixture(channel: 'offline_qr'), 'audience': {'recipients': 'CLIENT', 'extra': 'x'}, 'creative': {'note': 'y'}, 'fundingSource': 'platform'};
    await _pump(t, server);
    await _tap(t, 'mkt-tab-3');
    await _tap(t, 'mk-row-c2');
    await _tap(t, 'campaign-edit');
    await _tap(t, 'ops-submit');
    final body = server.bodies['PUT /campaigns/c2']! as Map<String, dynamic>;
    expect(body['startsAt'], '2027-01-10T00:00:00+05:00');
    expect(body['endsAt'], '2027-01-21T00:00:00+05:00');
    expect(body['audience'], {'recipients': 'CLIENT', 'extra': 'x'});
    expect(body['creative'], {'note': 'y'});
    expect(body['fundingSource'], 'platform');
  });

  testWidgets('automation: unavailable trigger explained; push needs an approved campaign', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-7');
    await _tap(t, 'auto-create');
    expect(find.textContaining('No funnel events'), findsOneWidget);
    await _enter(t, 'auto-name', 'Тест');
    await _enter(t, 'auto-inactive', '30');
    await _tap(t, 'ops-submit');
    expect(server.calls, isNot(contains('POST /automations')));
    await _select(t, 'auto-campaign', 'Тестовый пуш');
    await _tap(t, 'auto-preview');
    expect(find.textContaining('< 10'), findsOneWidget);
    await _tap(t, 'ops-submit');
    expect(server.bodies['POST /automations'], {
      'name': 'Тест',
      'definition': {
        'trigger': 'inactive_customer',
        'inactiveDays': 30,
        'conditions': {'all': <Object>[]},
        'delayMinutes': 0,
        'action': {'type': 'push', 'campaignId': 'c1'},
      },
    });
  });

  testWidgets('automation draft edit starts from the draft', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-7');
    await _tap(t, 'auto-a1');
    await _tap(t, 'auto-edit');
    expect(_key('auto-name'), findsNothing);
    // The stored trigger is not in this catalog: nothing is silently replaced.
    expect(_key('auto-delay'), findsNothing);
  });

  testWidgets('flags: switching needs confirmation', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-12');
    expect(find.textContaining('ZANGAR_META_ADS_ACCOUNT_ID'), findsOneWidget);
    await _tap(t, 'flag-marketing.deep_links');
    expect(server.calls, isNot(contains('PUT /flags/marketing.deep_links')));
    await _tap(t, 'ops-confirm');
    expect(server.bodies['PUT /flags/marketing.deep_links'], {'enabled': true});
  });

  testWidgets('deep link: counts shown; new link validated and posted', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-15');
    expect(find.textContaining('17'), findsWidgets);
    expect(find.textContaining('/l/test-link'), findsOneWidget);
    await _tap(t, 'link-create');
    await _enter(t, 'link-code', 'Bad Code');
    await _tap(t, 'ops-submit');
    expect(server.calls, isNot(contains('POST /deep-links')));
    await _enter(t, 'link-code', 'spring-qr');
    await _pick(t, 'link-vertical', 'home_services', multi: false);
    await _enter(t, 'link-utm-source', 'flyer');
    await _enter(t, 'link-utm-medium', 'qr');
    await _tap(t, 'ops-submit');
    expect(server.bodies['POST /deep-links'], {'code': 'spring-qr', 'target': 'home', 'vertical': 'home_services', 'utmSource': 'flyer', 'utmMedium': 'qr'});
  });

  testWidgets('store export shows texts and the reasons of skipped items', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-16');
    expect(_key('store-n1-ru'), findsOneWidget);
    expect(_key('store-skipped-n2'), findsOneWidget);
    await _tap(t, 'store-target-google_play');
    expect(server.queries['GET /content/export']!['target'], 'google_play');
  });

  testWidgets('AI settings: the owner edits, dollars are sent as micro-dollars', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-17');
    expect(find.text('20 USD'), findsOneWidget);
    await _tap(t, 'ai-edit');
    await _enter(t, 'ai-monthly', '12,5');
    await _tap(t, 'ops-submit');
    expect(server.bodies['PUT /ai/settings'], containsPair('monthlyLimitMicroUsd', 12500000));
  });

  testWidgets('banner cities and target are picked from the catalog', (t) async {
    final server = OpsServer();
    await _pump(t, server);
    await _tap(t, 'mkt-tab-1');
    await _tap(t, 'mkt-create');
    await _pick(t, 'mkt-f-cities', 'test-city');
    await _tap(t, 'mkt-action');
    await t.tap(find.byKey(const Key('mkt-action-category')).last);
    await t.pumpAndSettle();
    await _pick(t, 'mkt-f-target', 'cleaning', multi: false);
    expect(_key('mkt-f-cities-chip-test-city'), findsOneWidget);
    expect(_key('mkt-f-target-chip-cleaning'), findsOneWidget);
  });

  testWidgets('calendar shows library texts with a date', (t) async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5));
    final server = OpsServer();
    server.content = {...contentFixture(status: 'scheduled'), 'scheduledOn': '${now.year}-${'${now.month}'.padLeft(2, '0')}-15'};
    await _pump(t, server);
    await _tap(t, 'mkt-tab-6');
    expect(_key('cal-content-n1'), findsOneWidget);
    expect(server.queries['GET /content']!.keys, containsAll(['scheduledFrom', 'scheduledTo']));
  });

  testWidgets('phone, 200% text, three languages, dark: new screens lay out', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      for (final tab in ['mkt-tab-12', 'mkt-tab-15', 'mkt-tab-16', 'mkt-tab-17']) {
        await _pump(t, OpsServer(), size: const Size(360, 800), lang: lang, text: 2, theme: zangarDarkTheme());
        await _tap(t, tab);
        expect(t.takeException(), isNull, reason: '$lang $tab');
        await t.pumpWidget(const SizedBox());
      }
    }
  });
}
