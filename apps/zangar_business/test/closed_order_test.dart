import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';
import 'support/order_fixture.dart';

/// Ref 30: the cancelled/declined presentation.
void main() {
  Future<void> pump(WidgetTester t, FakeApi api, Order order, {Locale locale = const Locale('ru')}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 1800);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrderScreen(order: order, api: api),
      ),
    );
    await t.pumpAndSettle();
  }

  Order cancelled() => namedOrder(
    OrderStatus.cancelled,
    'c1',
    'Замена смесителя',
    priceType: 'fixed',
    priceFrom: 18000,
    cancelledBy: 'consumer',
    cancelReasonCategory: 'price',
  );

  final create = OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: DateTime(2026, 3, 5, 14, 20));
  final cancel = OrderEvent(action: 'cancel', toStatus: 'cancelled', actorRole: 'consumer', at: DateTime(2026, 3, 5, 15, 8));

  testWidgets('facts come first, then the chronology with the cancel time of the cancel event', (t) async {
    final api = FakeApi([])..eventData = [create, cancel];
    await pump(t, api, cancelled());

    final card = t.getTopLeft(find.byKey(const Key('order-cancelled-card'))).dy;
    final timeline = t.getTopLeft(find.byKey(const Key('closed-timeline'))).dy;
    expect(card < timeline, isTrue);
    expect(find.descendant(of: find.byKey(const Key('order-cancelled-card')), matching: find.text('Отменён клиентом: Цена')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('history-timeline-1')), matching: find.text('Отменён клиентом')), findsOneWidget);
    // BZ-V3-058 ends with the chronology: no rows that open the rest of the order.
    expect(find.byWidgetPredicate((w) => w.key.toString().contains('closed-row-')), findsNothing);
    expect(find.byKey(const Key('order-menu')), findsNothing);
    expect(find.text('Абая 10, кв. 25'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('without events the reason still comes from the order', (t) async {
    final api = FakeApi([]);
    await pump(t, api, cancelled());
    expect(find.text('Отменён клиентом: Цена'), findsOneWidget);
    expect(find.byKey(const Key('history-empty')), findsOneWidget);
  });

  testWidgets('a failed timeline offers a retry that loads it', (t) async {
    final api = FakeApi([])..eventsError = const OrdersApiException(500, 'boom');
    await pump(t, api, cancelled());
    expect(find.byKey(const Key('history-failed')), findsOneWidget);
    api
      ..eventsError = null
      ..eventData = [create, cancel];
    await t.tap(find.byKey(const Key('history-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('history-timeline-1')), findsOneWidget);
  });

  testWidgets('declined order: the auto-decline reason', (t) async {
    final api = FakeApi([])
      ..eventData = [
        create,
        OrderEvent(action: 'auto_decline', toStatus: 'declined', actorRole: 'system', at: DateTime(2026, 3, 5, 14, 50)),
      ];
    await pump(t, api, namedOrder(OrderStatus.declined, 'd1', 'Электрик'));
    expect(find.descendant(of: find.byKey(const Key('order-status')), matching: find.text('Отклонён')), findsOneWidget);
    expect(find.text('Причина отклонения'), findsOneWidget);
    expect(find.byKey(const Key('order-cancel-category')), findsOneWidget);
  });

  testWidgets('other states keep their presentation', (t) async {
    final api = FakeApi([]);
    await pump(t, api, namedOrder(OrderStatus.completed, 'k1', 'Электрик'));
    expect(find.byKey(const Key('closed-timeline')), findsNothing);
    expect(find.byKey(const Key('history-open')), findsOneWidget);
  });
}
