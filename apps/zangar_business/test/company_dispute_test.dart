import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/order_fixture.dart';
import 'support/shot.dart';

Order _order(OrderStatus status) => namedOrder(status, 'o1', 'Замена смесителя', specialistId: 'sp1', number: 'Z-100042', priceType: 'fixed', priceFrom: 9500);

OrderDispute _dispute(String openedBy, {DisputeStatus status = DisputeStatus.open}) => OrderDispute(
  id: 'd1',
  reason: 'quality',
  description: 'Смеситель подтекает',
  status: status,
  createdAt: DateTime(2026, 12, 30, 15),
  openedBy: openedBy,
);

const _approved = OrderEstimate(id: 'e1', extra: false, title: 'Смета', amountTenge: 9500, status: EstimateStatus.approved);
const _declined = OrderEstimate(id: 'e2', extra: true, title: 'Кран', amountTenge: 2500, status: EstimateStatus.rejected);

const _viewer = PartnerPermissions('VIEWER', {'DISPUTES_READ', 'BOOKINGS_READ_ALL'});

Widget _app(Widget home, {PartnerPermissions access = PartnerPermissions.open, Locale locale = const Locale('ru')}) => PartnerAccessScope(
  permissions: access,
  child: MaterialApp(
    theme: zangarLightTheme(),
    locale: locale,
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ),
);

Future<void> _pump(WidgetTester t, FakeApi api, {OrderStatus status = OrderStatus.inProgress, PartnerPermissions access = PartnerPermissions.open, Locale locale = const Locale('ru')}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 1600);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(OrderScreen(order: _order(status), api: api), access: access, locale: locale));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Finder _key(String key) => find.byKey(Key(key));

void main() {
  testWidgets('the company opens a dispute from an order in progress and lands in it', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)])..estimateData = [_approved, _declined];
    await _pump(t, api);
    // With a declined extra the entry is its row (BZ-V3-035 -> 160), not a button on the order.
    expect(_key('action-dispute-open'), findsNothing);
    await _tap(t, 'estimate-e2');
    expect(_key('order-declined-banner'), findsOneWidget);
    expect(find.textContaining('Клиент отклонил +'), findsOneWidget);
    expect(find.textContaining('Завершить за'), findsNothing); // this fake does not offer completion
    expect(_key('estimate-e2'), findsNothing);
    await _tap(t, 'action-dispute-open');
    expect(find.text('№Z-100042'), findsOneWidget);
    expect(_key('open-dispute-agreed'), findsOneWidget);
    expect(_key('open-dispute-declined'), findsOneWidget);

    await _tap(t, 'open-dispute-send');
    expect(find.text('Опишите, что произошло'), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('openDispute')), isEmpty);

    await _tap(t, 'open-dispute-reason-no_show');
    await t.enterText(_key('open-dispute-description'), '  Клиент не согласует сумму  ');
    await _tap(t, 'open-dispute-send');
    expect(api.calls, contains('openDispute:o1:no_show:Клиент не согласует сумму'));
    // The dispute itself: who opened it, the short reason, and that the company cannot decide it.
    expect(t.widget<Text>(_key('dispute-opened-by')).data, 'Компания');
    expect(find.text('Неявка'), findsOneWidget);
    expect(_key('dispute-decides'), findsOneWidget);

    await t.tap(find.byTooltip('Назад').last);
    await t.pumpAndSettle();
    expect(_key('order-dispute-banner'), findsOneWidget);
    expect(find.text('Компания открыла спор'), findsOneWidget);
    expect(_key('action-dispute-view'), findsOneWidget);
    expect(_key('action-dispute-open'), findsNothing);
  });

  testWidgets('without a declined extra the order itself keeps the way to open a dispute', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)])..estimateData = [_approved];
    await _pump(t, api);
    expect(_key('action-dispute-open'), findsOneWidget);
    expect(_key('order-declined-banner'), findsNothing);
    expect(_key('action-reschedule'), findsNothing); // the server refuses to move an order in progress
    expect(_key('order-map'), findsNothing);
    // BZ-V3-035 draws no photo report, customer or history rows; the stage bar opens the chronology.
    expect(_key('order-photo-report'), findsNothing);
    expect(_key('order-client-request'), findsNothing);
    await _tap(t, 'history-open');
    expect(_key('history-photos-row'), findsOneWidget);
  });

  testWidgets('a dispute the customer opened is shown on the order and names the customer', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)])..feedbackById['o1'] = OrderFeedback(disputes: [_dispute('consumer')]);
    await _pump(t, api);
    expect(find.text('Клиент открыл спор'), findsOneWidget);
    expect(_key('action-dispute-open'), findsNothing);
    await _tap(t, 'action-dispute-view');
    expect(t.widget<Text>(_key('dispute-opened-by')).data, 'Клиент');
  });

  testWidgets('a decided dispute leaves the way to open another one', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)])
      ..feedbackById['o1'] = OrderFeedback(disputes: [_dispute('consumer', status: DisputeStatus.rejected)]);
    await _pump(t, api);
    expect(_key('order-dispute-banner'), findsNothing);
    expect(_key('action-dispute-open'), findsOneWidget);
  });

  testWidgets('a role without DISPUTES_WRITE gets no control, but sees an open dispute', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)]);
    await _pump(t, api, access: _viewer);
    expect(_key('action-dispute-open'), findsNothing);

    await t.pumpWidget(const SizedBox());
    api.feedbackById['o1'] = OrderFeedback(disputes: [_dispute('consumer')]);
    await _pump(t, api, access: _viewer);
    expect(find.text('Решение примет ZANGAR.'), findsOneWidget);
    expect(_key('action-dispute-open'), findsNothing);
    await _tap(t, 'action-dispute-view');
    expect(_key('dispute-composer-input'), findsNothing);
  });

  testWidgets('no control outside an order in progress', (t) async {
    for (final status in [OrderStatus.accepted, OrderStatus.enRoute, OrderStatus.arrived, OrderStatus.completed, OrderStatus.cancelled]) {
      final api = FakeApi([_order(status)]);
      await t.pumpWidget(const SizedBox());
      await _pump(t, api, status: status);
      expect(_key('action-dispute-open'), findsNothing, reason: status.name);
      expect(_key('action-dispute-view'), findsNothing, reason: status.name);
    }
  });

  for (final (error, message) in [
    (const OrdersApiException(409, 'dispute_open'), 'По этому заказу уже открыт спор.'),
    (const OrdersApiException(409, 'invalid_state'), 'Спор можно открыть только по заказу в работе. Статус заказа изменился.'),
    (const OrdersApiException(403, 'insufficient_role'), 'Ваша роль не позволяет открыть спор.'),
    (const OrdersApiException(500, 'internal'), 'Не удалось открыть спор. Попробуйте ещё раз.'),
  ]) {
    testWidgets('refusal ${error.code} is explained', (t) async {
      final api = FakeApi([_order(OrderStatus.inProgress)])..openDisputeError = error;
      await _pump(t, api);
      await _tap(t, 'action-dispute-open');
      await t.enterText(_key('open-dispute-description'), 'Не согласна сумма');
      await _tap(t, 'open-dispute-send');
      expect(find.text(message), findsOneWidget);
      // Only a passing failure may be sent again.
      expect(t.widget<FilledButton>(_key('open-dispute-send')).onPressed == null, error.status != 500);
    });
  }

  test('the request and openedBy follow the server contract', () async {
    late http.Request sent;
    final client = MockClient((request) async {
      sent = request;
      return http.Response(
        jsonEncode({'id': 'd7', 'bookingId': 'o1', 'reason': 'price', 'description': 'x', 'status': 'open', 'createdAt': '2026-12-30T10:00:00Z', 'openedBy': 'business'}),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = HttpOrdersApi(baseUrl: 'http://hs.test', send: (build) async => http.Response.fromStream(await client.send(build())));
    final dispute = await api.openDispute('o1', reason: 'price', description: 'x');
    expect(sent.method, 'POST');
    expect(sent.url.path, '/api/v1/partner/booking-requests/o1/disputes');
    expect(jsonDecode(sent.body), {'reason': 'price', 'description': 'x'});
    expect(dispute.openedBy, 'business');
    expect(dispute.status, DisputeStatus.open);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('capture company dispute ($lang)', skip: !shotsEnabled, (t) async {
      final locale = Locale(lang);
      Future<void> shot(String name, FakeApi api, [Future<void> Function(WidgetTester)? then]) async {
        await t.pumpWidget(const SizedBox());
        await captureScreen(t, 'a1_${name}_$lang', OrderScreen(order: _order(OrderStatus.inProgress), api: api), logical: const Size(390, 844), locale: locale, settle: (t) async {
          await t.pumpAndSettle();
          if (then != null) await then(t);
        });
      }

      FakeApi plain() => FakeApi([_order(OrderStatus.inProgress)])..estimateData = [_approved, _declined];
      FakeApi disputed(String by) => plain()..feedbackById['o1'] = OrderFeedback(disputes: [_dispute(by)]);

      await shot('160_order', plain());
      await shot('161_form', plain(), (t) async {
        await _tap(t, 'estimate-e2');
        await _tap(t, 'action-dispute-open');
        await t.enterText(_key('open-dispute-description'), 'Клиент не согласует доп. позицию +2 500 ₸, хотя заменили ещё кран и подводку.');
        await t.pumpAndSettle();
      });
      await shot('162_dispute_company', disputed('business'), (t) => _tap(t, 'action-dispute-view'));
      await shot('164_order_customer', disputed('consumer'));
      await shot('165_dispute_customer', disputed('consumer'), (t) => _tap(t, 'action-dispute-view'));
    });
  }
}
