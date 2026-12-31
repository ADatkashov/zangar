import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/security_trust/trust_api.dart';
import 'package:zangar_control/security_trust/trust_models.dart';
import 'package:zangar_control/ui/security_trust/trust_en.dart';
import 'package:zangar_control/ui/security_trust/trust_kk.dart';
import 'package:zangar_control/ui/security_trust/trust_ru.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/admin_fakes.dart';
import 'support/trust_fake.dart';

Future<FakeTrust> _open(
  WidgetTester t, {
  Set<String> perms = trustPerms,
  FakeTrust? trust,
  Size size = const Size(1400, 900),
  String locale = 'ru',
  Brightness brightness = Brightness.light,
  String? tab,
}) async {
  final api = trust ?? FakeTrust();
  final access = trustAccess(perms);
  await setView(t, size, locale: locale, brightness: brightness);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => AccessScope(access: access, child: child!),
      home: trustShell(access, api),
    ),
  );
  await access.load();
  await t.pumpAndSettle();
  await go(t, 'tab-trust');
  if (tab != null) await _tap(t, 'trust-tab-$tab');
  return api;
}

Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> _confirm(WidgetTester t, String reason) async {
  expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull, reason: 'reason is mandatory');
  await t.enterText(find.byKey(const Key('trust-reason')), reason);
  await t.pumpAndSettle();
  await _tap(t, 'trust-confirm');
}

Future<void> _pick(WidgetTester t, String key, String option) async {
  await _tap(t, key);
  await t.tap(find.text(option).last);
  await t.pumpAndSettle();
}

void main() {
  test('ru, kk and en have the same words', () {
    expect(trustKk.keys.toSet(), trustRu.keys.toSet());
    expect(trustEn.keys.toSet(), trustRu.keys.toSet());
    for (final code in [
      ...trustEventTypes,
      ...trustSeverities,
      ...trustResults,
      ...incidentStatuses,
      ...incidentSeverities,
      ...incidentCategories,
      ...caseStatuses,
      ...ruleModes,
    ]) {
      expect(trustRu, contains(code));
    }
  });

  test('incident statuses move one step; only resolved reopens', () {
    expect(nextIncidentStatuses('OPEN'), ['TRIAGED']);
    expect(nextIncidentStatuses('RESOLVED'), ['CLOSED', 'OPEN']);
    expect(nextIncidentStatuses('CLOSED'), isEmpty);
  });

  test('HTTP client sends the documented paths, filters and bodies', () async {
    final seen = <http.Request>[];
    var status = 200;
    var answer = <String, Object?>{'total': 0, 'items': <Object?>[]};
    final api = HttpTrustApi(
      baseUrl: 'https://control.test',
      send: (build) async {
        final request = build() as http.Request;
        seen.add(request);
        return http.Response(jsonEncode(answer), status);
      },
    );
    await api.events(
      EventFilter(severity: 'HIGH', actor: 'a b', from: DateTime.utc(2026, 12, 1), sort: 'severity', order: 'asc'),
      offset: 20,
    );
    expect(seen.last.url.path, '/api/v1/control/security/events');
    expect(seen.last.url.queryParameters, {
      'severity': 'HIGH',
      'actor': 'a b',
      'from': '2026-12-01T00:00:00.000Z',
      'sort': 'severity',
      'order': 'asc',
      'limit': '20',
      'offset': '20',
    });
    await api.fraudCases(status: 'OPEN');
    expect(seen.last.url.queryParameters, {'status': 'OPEN', 'limit': '20', 'offset': '0'});

    status = 409;
    answer = {'code': 'version_conflict', 'correlationId': 'c-9'};
    await expectLater(
      api.assignIncident('i 1', assignee: null, reason: 'r', version: 3),
      throwsA(isA<ControlApiException>().having((e) => e.code, 'code', 'version_conflict')),
    );
    expect(seen.last.method, 'PUT');
    expect(seen.last.url.path, '/api/v1/control/security/incidents/i%201/assignment');
    expect(jsonDecode(seen.last.body), {'assignee': null, 'reason': 'r', 'version': 3});
    await expectLater(api.changeStatus('i', status: 'TRIAGED', reason: 'r', version: 1), throwsA(isA<ControlApiException>()));
    expect((seen.last.method, seen.last.url.path), ('POST', '/api/v1/control/security/incidents/i/status'));
    await expectLater(
      api.changeRule('k', mode: 'DISABLED', threshold: 2, windowMinutes: 5, reason: 'r', version: 1),
      throwsA(isA<ControlApiException>()),
    );
    expect(seen.last.url.path, '/api/v1/control/security/rules/k');
    expect(jsonDecode(seen.last.body), {'mode': 'DISABLED', 'threshold': 2, 'windowMinutes': 5, 'reason': 'r', 'version': 1});
  });

  testWidgets('without SECURITY_READ the section is not listed', (t) async {
    final access = trustAccess({'ADMINS_MANAGE'});
    await setView(t, const Size(1400, 900));
    await t.pumpWidget(MaterialApp(theme: zangarLightTheme(), home: trustShell(access, FakeTrust())));
    await access.load();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tab-trust')), findsNothing);
    access.reset();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tab-trust')), findsNothing);
    expect(access.can(Perm.adminsManage), isFalse);
  });

  testWidgets('dashboard shows the summary and reloads for another period', (t) async {
    final api = await _open(t);
    expect(find.byKey(const Key('trust-summary')), findsOneWidget);
    expect(find.text('Отказ в доступе'), findsOneWidget);
    await _tap(t, 'trust-days-7');
    expect(api.calls, contains('summary:7'));
  });

  testWidgets('dashboard: empty, forbidden and error with retry', (t) async {
    final api = FakeTrust()..readError = trustForbiddenError;
    await _open(t, trust: api);
    expect(find.byKey(const Key('load-forbidden')), findsOneWidget);
    api.readError = const ControlApiException(500, 'http_500');
    await _tap(t, 'trust-refresh');
    expect(find.byKey(const Key('load-error')), findsOneWidget);
    api
      ..readError = null
      ..empty = true;
    await _tap(t, 'trust-refresh');
    expect(find.text('Нет данных за период'), findsWidgets);
  });

  testWidgets('events: server filters, sort and pages', (t) async {
    final api = await _open(t, tab: 'events');
    expect(find.byKey(const Key('trust-event-1')), findsOneWidget);
    await _pick(t, 'trust-filter-severity-0', 'Высокая');
    await _pick(t, 'trust-filter-sort-0', 'Сначала важные');
    await t.enterText(find.byKey(const Key('trust-filter-actor')), ' subject-1 ');
    await _tap(t, 'trust-apply');
    expect(api.lastFilter!.severity, 'HIGH');
    expect(api.lastFilter!.actor, 'subject-1');
    expect((api.lastFilter!.sort, api.lastFilter!.order), ('severity', 'desc'));
    await t.scrollUntilVisible(find.byKey(const Key('paged-next')), 400, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await t.pumpAndSettle();
    await _tap(t, 'paged-next');
    expect(api.eventOffsets.last, 20);
    await _tap(t, 'trust-reset');
    expect(api.lastFilter!.severity, isNull);
    expect(api.eventOffsets.last, 0);
  });

  testWidgets('events on a phone: filters fold and the empty state fits', (t) async {
    final api = FakeTrust()..empty = true;
    await _open(t, trust: api, size: const Size(360, 640), tab: 'events');
    expect(find.byKey(const Key('paged-empty')), findsOneWidget);
    await _tap(t, 'trust-filters-toggle');
    expect(find.byKey(const Key('trust-filter-actor')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('incident changes need a reason and carry the version', (t) async {
    final api = await _open(t, tab: 'incidents');
    await _tap(t, 'incident-inc-1');
    expect(find.byKey(const Key('timeline-1')), findsOneWidget);

    await _tap(t, 'incident-status-change');
    await _confirm(t, 'разобрали');
    expect(api.calls, contains('status:TRIAGED:разобрали:1'));

    await _tap(t, 'incident-severity-change');
    await _confirm(t, 'выше');
    expect(api.calls, contains('severity:P0:выше:2'));

    await _tap(t, 'incident-assign');
    await _pick(t, 'incident-assignee', 'Ayan Admin (Я)');
    await _confirm(t, 'беру');
    expect(api.calls, contains('assign:me-1:беру:3'));
  });

  testWidgets('assigning cannot silently drop an assignee missing from the list', (t) async {
    final api = FakeTrust()..incidentState = incidentJson(assignee: 'gone-operator');
    await _open(t, trust: api, tab: 'incidents');
    await _tap(t, 'incident-inc-1');
    await _tap(t, 'incident-assign');
    await t.enterText(find.byKey(const Key('trust-reason')), 'r');
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
  });

  testWidgets('a cancelled confirmation changes nothing', (t) async {
    final api = await _open(t, tab: 'incidents');
    await _tap(t, 'incident-inc-1');
    await _tap(t, 'incident-status-change');
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('status:')), isEmpty);
  });

  testWidgets('version conflict is explained and the incident is read again', (t) async {
    final api = await _open(t, tab: 'incidents');
    await _tap(t, 'incident-inc-1');
    api.writeError = const ControlApiException(409, 'version_conflict');
    final reads = api.calls.where((c) => c == 'incident:inc-1').length;
    await _tap(t, 'incident-status-change');
    await _confirm(t, 'x');
    expect(find.textContaining('Запись изменилась'), findsOneWidget);
    expect(api.calls.where((c) => c == 'incident:inc-1').length, reads + 1);
  });

  testWidgets('a closed incident offers no actions', (t) async {
    await _open(t, trust: FakeTrust()..incidentState = incidentJson(status: 'CLOSED'), tab: 'incidents');
    await _tap(t, 'incident-inc-1');
    expect(find.byKey(const Key('incident-closed')), findsOneWidget);
    expect(find.byKey(const Key('incident-assign')), findsNothing);
  });

  testWidgets('create incident', (t) async {
    final api = await _open(t, tab: 'incidents');
    await _tap(t, 'incident-new');
    await t.enterText(find.byKey(const Key('incident-title')), 'Утечка');
    await t.pumpAndSettle();
    await _tap(t, 'incident-create');
    await _confirm(t, 'нашли в логах');
    expect(api.calls, contains('create:Утечка:ACCESS:P2:нашли в логах'));
    expect(find.byKey(const Key('incident-new')), findsOneWidget);
  });

  testWidgets('fraud case: signals, history and one decision', (t) async {
    final api = await _open(t, tab: 'fraud');
    await _tap(t, 'case-case-1');
    expect(find.byKey(const Key('signal-0')), findsOneWidget);
    expect(find.textContaining('GET /api/v1/partner/me'), findsOneWidget);
    expect(find.byKey(const Key('case-history-0')), findsOneWidget);
    await _tap(t, 'case-false-positive');
    await _confirm(t, 'тестовый аккаунт');
    expect(api.calls, contains('decide:FALSE_POSITIVE:тестовый аккаунт'));
    expect(find.byKey(const Key('case-confirm')), findsNothing);
  });

  testWidgets('policies: another operator\'s draft can be approved, then an earlier text restored', (t) async {
    final api = await _open(t, tab: 'policies');
    await _tap(t, 'policy-backup');
    expect(find.byKey(const Key('policy-new')), findsNothing);
    await _tap(t, 'policy-approve-2');
    await _confirm(t, 'проверено');
    expect(api.calls, contains('decide-policy:backup:2:APPROVED:проверено'));
    await _tap(t, 'policy-restore-1');
    await _confirm(t, 'вернуть');
    expect(api.calls, contains('draft:backup:2:1:вернуть'));
  });

  testWidgets('policies: an author cannot approve their own draft', (t) async {
    await _open(t, trust: FakeTrust()..policyAuthor = 'me-1', tab: 'policies');
    await _tap(t, 'policy-backup');
    expect(find.byKey(const Key('policy-approve-2')), findsNothing);
    expect(find.byKey(const Key('policy-reject-2')), findsOneWidget);
  });

  testWidgets('policies: an empty one is written; without SECURITY_MANAGE nothing is offered', (t) async {
    final api = await _open(t, trust: FakeTrust()..empty = true, tab: 'policies');
    await _tap(t, 'policy-backup');
    await _tap(t, 'policy-new');
    await t.enterText(find.byKey(const Key('policy-title')), 'Копии');
    await t.enterText(find.byKey(const Key('policy-body')), 'Текст');
    await t.pumpAndSettle();
    await _confirm(t, 'первая');
    expect(api.calls, contains('draft:backup:0:Копии|Текст:первая'));
    await _tap(t, 'trust-back');
    await _open(t, perms: {'SECURITY_READ'}, tab: 'policies');
    await _tap(t, 'policy-backup');
    expect(find.byKey(const Key('policy-new')), findsNothing);
    expect(find.byKey(const Key('policy-approve-2')), findsNothing);
  });

  testWidgets('rules: history and a new version', (t) async {
    final api = await _open(t, tab: 'rules');
    // ENFORCE is offered only for the rule whose refusal the server implements.
    await _tap(t, 'rule-change-client_booking_burst');
    await t.tap(find.byKey(const Key('rule-mode')));
    await t.pumpAndSettle();
    expect(find.text('Отклонять действие'), findsWidgets);
    await t.tapAt(const Offset(1, 1));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(1, 1));
    await t.pumpAndSettle();
    await _tap(t, 'rule-change-repeated_access_denied');
    await t.tap(find.byKey(const Key('rule-mode')));
    await t.pumpAndSettle();
    expect(find.text('Отклонять действие'), findsNothing);
    await t.tapAt(const Offset(1, 1));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(1, 1));
    await t.pumpAndSettle();
    await _tap(t, 'rule-history-client_booking_burst');
    expect(find.byKey(const Key('rule-versions')), findsOneWidget);
    await _tap(t, 'trust-back');
    await _tap(t, 'rule-change-client_booking_burst');
    await t.enterText(find.byKey(const Key('rule-threshold')), '1');
    await t.enterText(find.byKey(const Key('trust-reason')), 'ниже порог');
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull, reason: 'out of range');
    await t.enterText(find.byKey(const Key('rule-threshold')), '12');
    await t.pumpAndSettle();
    await _tap(t, 'trust-confirm');
    expect(api.calls, contains('rule:client_booking_burst:MONITOR_ONLY:12:60:ниже порог:2'));
  });

  testWidgets('roles show the permissions in words', (t) async {
    await _open(t, tab: 'roles');
    expect(find.byKey(const Key('role-support')), findsOneWidget);
    expect(find.text('Просмотр клиентов'), findsOneWidget);
    expect(find.text('Супер-администратор'), findsOneWidget);
  });

  testWidgets('deletion requests: switched-off execution is said, the status filter reaches the server', (t) async {
    final api = await _open(t, tab: 'deletions');
    expect(find.byKey(const Key('deletion-off')), findsOneWidget);
    expect(find.textContaining('0f6b2a9e-5d1c-4a7e-9a51-2c6f0e1b7d34'), findsOneWidget);
    await _pick(t, 'deletion-filter-status', 'Отменён');
    expect(api.calls, contains('deletions cancelled'));
    expect(find.text('Запросов нет'), findsOneWidget);
  });

  testWidgets('SECURITY_READ alone shows no actions', (t) async {
    await _open(t, perms: {'SECURITY_READ'}, tab: 'incidents');
    expect(find.byKey(const Key('incident-new')), findsNothing);
    await _tap(t, 'incident-inc-1');
    expect(find.byKey(const Key('incident-assign')), findsNothing);
    await _tap(t, 'trust-back');
    await _tap(t, 'trust-tab-fraud');
    await _tap(t, 'case-case-1');
    expect(find.byKey(const Key('case-confirm')), findsNothing);
    await _tap(t, 'trust-back');
    await _tap(t, 'trust-tab-rules');
    expect(find.byKey(const Key('rule-change-client_booking_burst')), findsNothing);
    expect(find.byKey(const Key('rule-history-client_booking_burst')), findsOneWidget);
  });

  for (final (size, locale, brightness) in [
    (const Size(360, 640), 'kk', Brightness.dark),
    (const Size(1400, 900), 'en', Brightness.light),
  ]) {
    testWidgets('every tab lays out at ${size.width} $locale', (t) async {
      await _open(t, size: size, locale: locale, brightness: brightness);
      for (final tab in ['dashboard', 'events', 'incidents', 'fraud', 'rules', 'roles', 'deletions']) {
        await _tap(t, 'trust-tab-$tab');
        expect(t.takeException(), isNull, reason: tab);
      }
    });
  }
}
