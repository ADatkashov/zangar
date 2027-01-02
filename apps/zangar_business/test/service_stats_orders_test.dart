import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_business/ui/service_stats_screen.dart';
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
  // BZ-V3-102 ends at the revenue note: no booking list, even when the orders API is there.
  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('statistics: no recent orders; lays out at 320 dp with 200% text in $lang', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(t, FakeApi([_own('1', DateTime(2026, 12, 1, 10))]), size: const Size(320, 3000), lang: lang);
      expect(find.byKey(const Key('svc-stats-chart')), findsOneWidget);
      expect(find.byKey(const Key('svc-recent-orders')), findsNothing);
      expect(find.byKey(const Key('svc-recent-1')), findsNothing);
      expect(find.text('Замена смесителя'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
