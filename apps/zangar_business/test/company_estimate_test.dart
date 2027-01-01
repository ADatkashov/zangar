import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/work_report.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/order_fixture.dart';
import 'support/shot.dart';

Order _order(OrderStatus status) => namedOrder(status, 'o1', 'Замена смесителя', specialistId: 'sp1', number: 'Z-100042', priceType: 'from', priceFrom: 9500);

const _proposed = OrderEstimate(id: 'e1', extra: false, title: 'Смета', amountTenge: 9500, status: EstimateStatus.proposed);
const _approved = OrderEstimate(id: 'e2', extra: false, title: 'Смета', amountTenge: 9500, status: EstimateStatus.approved);
const _viewer = PartnerPermissions('VIEWER', {'BOOKINGS_READ_ALL'});
const _staff = PartnerPermissions('STAFF', {'BOOKINGS_WRITE_ASSIGNED'});

class _Api extends FakeApi implements WorkReportApi {
  _Api(super.orders);
  Object? proposeError;
  final sent = <({bool extra, String title, int amount, String? note, List<EstimateDraftLine> lines})>[];

  @override
  Future<void> proposeEstimate(String orderId, {required bool extra, required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines}) async {
    sent.add((extra: extra, title: title, amount: amountTenge, note: note, lines: lines));
    if (proposeError != null) throw proposeError!;
    estimateData = [...estimateData, OrderEstimate(id: 'new', extra: extra, title: title, amountTenge: amountTenge, status: EstimateStatus.proposed)];
  }

  @override
  Future<WorkReport> report(String orderId) async => const WorkReport();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

_Api _api([OrderStatus status = OrderStatus.inProgress, List<OrderEstimate> estimates = const []]) => _Api([_order(status)])..estimateData = estimates;

Future<void> _pump(WidgetTester t, _Api api, {PartnerPermissions access = PartnerPermissions.open}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 2000);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(PartnerAccessScope(
    permissions: access,
    child: MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: OrderScreen(order: api.orders.single, api: api),
    ),
  ));
  await t.pumpAndSettle();
}

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _fill(WidgetTester t) async {
  await t.enterText(_key('edit-line-title-0'), 'Замена крана');
  await t.enterText(_key('edit-line-qty-0'), '2');
  await t.enterText(_key('edit-line-price-0'), '1250');
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the company proposes a price and the order then shows it as waiting', (t) async {
    final api = _api();
    await _pump(t, api);
    await _tap(t, 'estimate-propose');

    await _tap(t, 'estimate-edit-save');
    expect(_key('estimate-edit-error'), findsOneWidget);
    expect(api.sent, isEmpty);

    await _fill(t);
    await _tap(t, 'estimate-edit-save');
    final p = api.sent.single;
    expect((p.extra, p.title, p.amount, p.lines.single.title, p.lines.single.qty), (false, 'Замена смесителя', 2500, 'Замена крана', 2));
    expect(_key('estimate-edit-form'), findsNothing);
    expect(_key('estimate-new'), findsOneWidget);
    expect(find.textContaining('ждёт ответа клиента'), findsOneWidget);
    expect(_key('estimate-propose'), findsNothing);
  });

  testWidgets('after an approved price the form starts as extra work', (t) async {
    final api = _api(OrderStatus.arrived, const [_approved]);
    await _pump(t, api, access: _staff);
    await _tap(t, 'estimate-propose');
    await _fill(t);
    await _tap(t, 'estimate-edit-save');
    expect(api.sent.single.extra, isTrue);
  });

  testWidgets('no control while a price waits, outside the on-site states, or without the permission', (t) async {
    await _pump(t, _api(OrderStatus.inProgress, const [_proposed]));
    expect(find.textContaining('ждёт ответа клиента'), findsOneWidget);
    expect(_key('estimate-propose'), findsNothing);
    for (final status in [OrderStatus.accepted, OrderStatus.enRoute, OrderStatus.completed, OrderStatus.cancelled]) {
      await _pump(t, _api(status));
      expect(_key('estimate-propose'), findsNothing, reason: status.name);
    }
    await _pump(t, _api(), access: _viewer);
    expect(_key('estimate-propose'), findsNothing);
  });

  for (final (error, message, retry) in const [
    (OrdersApiException(409, 'estimate_pending'), 'По этому заказу уже есть цена, которая ждёт ответа клиента.', false),
    (OrdersApiException(409, 'invalid_state'), 'Цену можно предложить только по заказу на месте или в работе. Статус заказа изменился.', false),
    (OrdersApiException(500, 'internal'), null, true),
  ]) {
    testWidgets('refusal ${error.code} is explained', (t) async {
      final api = _api()..proposeError = error;
      await _pump(t, api);
      await _tap(t, 'estimate-propose');
      await _fill(t);
      await _tap(t, 'estimate-edit-save');
      expect(_key('estimate-edit-error'), findsOneWidget);
      if (message != null) expect(find.text(message), findsOneWidget);
      expect(t.widget<FilledButton>(_key('estimate-edit-save')).onPressed != null, retry);
    });
  }

  test('the request follows the server contract', () async {
    late http.Request request;
    final client = MockClient((r) async {
      request = r;
      return http.Response('{}', 201);
    });
    final api = HttpWorkReportApi(baseUrl: 'http://hs.test', send: (build) async => http.Response.fromStream(await client.send(build())));
    await api.proposeEstimate('o1', extra: true, title: 'Кран', amountTenge: 2500, note: '  ', lines: const [
      EstimateDraftLine(kind: 'service', title: 'Замена', qty: 2, unit: 'усл', unitPriceTenge: 1250),
    ]);
    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/partner/booking-requests/o1/estimates');
    expect(jsonDecode(request.body), {
      'kind': 'extra',
      'title': 'Кран',
      'amountTenge': 2500,
      'lines': [
        {'kind': 'service', 'title': 'Замена', 'qty': 2, 'unit': 'усл', 'unitPriceTenge': 1250},
      ],
    });
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('capture company price proposal ($lang)', skip: !shotsEnabled, (t) async {
      Future<void> shot(String name, [Future<void> Function(WidgetTester)? then]) async {
        await t.pumpWidget(const SizedBox());
        final api = _api();
        await captureScreen(t, 'a1_price_${name}_$lang', OrderScreen(order: api.orders.single, api: api), logical: const Size(390, 844), locale: Locale(lang), settle: (t) async {
          await t.pumpAndSettle();
          if (then != null) await then(t);
        });
      }

      await shot('order', (t) async {
        await t.scrollUntilVisible(_key('estimate-propose'), 200, scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
      });
      await shot('form', (t) async {
        await t.scrollUntilVisible(_key('estimate-propose'), 200, scrollable: find.byType(Scrollable).first);
        await _tap(t, 'estimate-propose');
        await _fill(t);
      });
    });
  }
}
