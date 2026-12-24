import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_business/ui/service_recent_orders.dart';
import 'package:zangar_business/ui/service_stats_screen.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';
import 'service_fixtures.dart';

Order _own(String id, DateTime slot, {String service = 'svc1'}) => Order(
  id: id,
  status: OrderStatus.completed,
  serviceTitle: 'Замена смесителя',
  slot: slot,
  street: 'Абая 10',
  apartment: '25',
  version: 1,
  serviceId: service,
  orderNumber: 'Z-$id',
  priceType: 'fixed',
  priceFrom: 8000,
);

Future<void> _pump(WidgetTester t, FakeApi orders, {Size size = const Size(400, 1600), String lang = 'ru'}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final services = FakeServices([offer(id: 'svc1', title: 'Замена смесителя')]);
  await t.pumpWidget(
    OrdersScope(
      api: orders,
      child: MaterialApp(
        theme: zangarLightTheme(),
        locale: Locale(lang),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ServiceStatsScreen(api: services, offer: services.items.single),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('order time reads today, yesterday or the date', () {
    final s = Strings('ru');
    final now = DateTime(2026, 12, 24, 0, 5);
    expect(serviceOrderTime(s, DateTime(2026, 12, 24, 9, 24), now), 'Сегодня, 09:24');
    expect(serviceOrderTime(s, DateTime(2026, 12, 23, 18, 7), now), 'Вчера, 18:07');
    expect(serviceOrderTime(s, DateTime(2026, 12, 8, 10), now), '8 дек, 10:00');
  });

  testWidgets('recent orders: only this service, newest first, two rows and the full list', (t) async {
    final api = FakeApi([
      _own('1', DateTime(2026, 12, 1, 10)),
      _own('2', DateTime(2026, 12, 9, 10)),
      _own('3', DateTime(2026, 12, 5, 10)),
      _own('other', DateTime(2026, 12, 20, 10), service: 'svc2'),
    ]);
    await _pump(t, api);
    expect(find.byKey(const Key('svc-recent-2')), findsOneWidget);
    expect(find.byKey(const Key('svc-recent-3')), findsOneWidget);
    expect(find.byKey(const Key('svc-recent-1')), findsNothing);
    expect(find.byKey(const Key('svc-recent-other')), findsNothing);
    expect(t.getTopLeft(find.byKey(const Key('svc-recent-2'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('svc-recent-3'))).dy));
    await t.tap(find.byKey(const Key('svc-recent-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-all-orders-screen')), findsOneWidget);
    expect(find.byKey(const Key('svc-recent-1')), findsOneWidget);
    expect(find.byKey(const Key('svc-recent-other')), findsNothing);
  });

  testWidgets('recent orders: a row opens the order', (t) async {
    await _pump(t, FakeApi([_own('1', DateTime(2026, 12, 1, 10))]));
    expect(find.byKey(const Key('svc-recent-all')), findsNothing); // nothing more to show
    await t.tap(find.byKey(const Key('svc-recent-1')));
    await t.pumpAndSettle();
    expect(find.byType(OrderScreen), findsOneWidget);
  });

  testWidgets('recent orders: empty, then a failed load with retry', (t) async {
    await _pump(t, FakeApi([]));
    expect(find.byKey(const Key('svc-recent-empty')), findsOneWidget);
    final api = FakeApi([_own('1', DateTime(2026, 12, 1, 10))])..listError = Exception('offline');
    await t.pumpWidget(const SizedBox());
    await _pump(t, api);
    expect(find.byKey(const Key('svc-recent-retry')), findsOneWidget);
    api.listError = null;
    await t.tap(find.byKey(const Key('svc-recent-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-recent-1')), findsOneWidget);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('recent orders lay out at 320 dp with 200% text in $lang', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(t, FakeApi([_own('1', DateTime(2026, 12, 1, 10))]), size: const Size(320, 3000), lang: lang);
      expect(find.byKey(const Key('svc-recent-1')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
