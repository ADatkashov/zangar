import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/restrictions/restrictions_api.dart';
import 'package:zangar_control/ui/restrictions/restrictions_screen.dart';

import 'support/restrictions_fake.dart';

Future<void> _pump(WidgetTester t, FakeRestrictions api, {List<String> kinds = const ['client', 'specialist']}) async {
  t.view.physicalSize = const Size(1200, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: RestrictionsScreen(api: api, kinds: kinds)),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('deciding an appeal needs a reason; cancelling sends nothing', (t) async {
    final api = FakeRestrictions();
    await _pump(t, api);
    expect(find.textContaining('создавать новые заказы'), findsOneWidget);
    expect(find.textContaining('Не записана'), findsOneWidget);
    await t.tap(find.byKey(const Key('appeal-accept-r1')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('decide')), isEmpty);

    await t.tap(find.byKey(const Key('appeal-reject-r1')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('trust-reason')), 'Подтверждено компанией');
    await t.pump();
    await t.tap(find.byKey(const Key('trust-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('decide:r1:false:Подтверждено компанией'));
    expect(find.text('Сохранено'), findsOneWidget);
  });

  testWidgets('lift, history and the appeal filter', (t) async {
    final api = FakeRestrictions();
    await _pump(t, api);
    expect(api.calls.first, 'list:::active:false:20:0');
    await t.tap(find.byKey(const Key('restriction-lift-r2')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('trust-reason')), 'проверен');
    await t.pump();
    await t.tap(find.byKey(const Key('trust-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('lift:r2:проверен'));

    await t.tap(find.byKey(const Key('restriction-filter-pending')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('restriction-r2')), findsNothing);
    await t.tap(find.byKey(const Key('restriction-history-r1')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'list:client:c-1:all:false:20:0');
    expect(find.byKey(const Key('restriction-history-back')), findsOneWidget);
  });

  testWidgets('empty, error with retry, and a single permitted kind', (t) async {
    final api = FakeRestrictions([])..error = const ControlApiException(500, 'internal_error');
    await _pump(t, api, kinds: const ['client']);
    expect(find.byKey(const Key('load-error')), findsOneWidget);
    expect(find.byKey(const Key('restriction-filter-kind')), findsNothing);
    api.error = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.text('Ограничений не найдено'), findsOneWidget);
  });

  testWidgets('texts erased with the account are said to be removed, not invented', (t) async {
    final api = FakeRestrictions([
      Restriction.fromJson({
        'id': 'r9',
        'subjectType': 'client',
        'subjectId': 'c-9',
        'source': 'operator',
        'createdAt': '2026-12-01T00:00:00Z',
        'erasedAt': '2026-12-20T00:00:00Z',
        'appeal': {'status': 'pending', 'message': null, 'createdAt': '2026-12-02T00:00:00Z'},
      }),
    ]);
    await _pump(t, api);
    expect(find.textContaining('Удалено вместе с аккаунтом'), findsNWidgets(2));
    expect(find.textContaining('Не записана'), findsNothing);
  });

  test('the client sends filters, the decision and the lift as the contract declares', () async {
    final sent = <http.Request>[];
    final api = HttpRestrictionsApi(
      baseUrl: 'https://h',
      send: (build) async {
        final request = build() as http.Request;
        sent.add(request);
        return http.Response(jsonEncode({'total': 0, 'items': <Object>[]}), 200);
      },
    );
    await api.list(subjectType: 'client', pendingAppeal: true, offset: 20);
    await api.decide('r1', accept: true, reason: 'ok');
    await api.lift(FakeRestrictions.sample()[1], reason: 'done');
    expect(sent[0].url.queryParameters, {'subjectType': 'client', 'state': 'active', 'pendingAppeal': 'true', 'limit': '20', 'offset': '20'});
    expect(sent[1].url.path, '/api/v1/control/restrictions/r1/appeal-decision');
    expect(jsonDecode(sent[1].body), {'decision': 'accept', 'reason': 'ok'});
    expect(sent[2].method, 'PUT');
    expect(jsonDecode(sent[2].body), {'restricted': false, 'reason': 'done'});
  });
}
