import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi, pump;
import 'service_fixtures.dart';
import 'support/order_fixture.dart';

void main() {
  testWidgets('reviews: aggregates per-order reviews of completed orders only', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010'),
      namedOrder(OrderStatus.completed, 'done2', 'Сантехник', number: 'Z-100011'),
      namedOrder(OrderStatus.pending, 'new', 'Уборка'),
    ]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Отлично', createdAt: DateTime(2026, 12, 9, 12)),
    );
    api.feedbackById['done2'] = OrderFeedback(
      review: OrderReview(rating: 3, comment: 'Нормально', createdAt: DateTime(2026, 12, 10, 12)),
    );
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(find.byKey(const Key('review-card-done2')), findsOneWidget);
    // BZ-V3-121: the average and the count are two lines of one card.
    expect(find.text('4,0'), findsOneWidget);
    expect(find.text('2 отзыва'), findsOneWidget);
    expect(find.text('Отлично'), findsOneWidget);
    expect(api.calls, contains('feedback:done1'));
    expect(api.calls, isNot(contains('feedback:new')));
  });

  testWidgets('hub: the services and reviews rows carry server figures', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.completed, 'done1', 'Электрик'),
      namedOrder(OrderStatus.completed, 'done2', 'Сантехник'),
    ]);
    api.feedbackById['done1'] = OrderFeedback(review: OrderReview(rating: 5, comment: '', createdAt: DateTime(2026, 12, 9)));
    api.feedbackById['done2'] = OrderFeedback(review: OrderReview(rating: 4, comment: '', createdAt: DateTime(2026, 12, 10)));
    // Hidden and archived offers are not active; one under moderation is listed among the active ones.
    final services = FakeServices([
      offer(),
      offer(id: 'o2'),
      offer(id: 'o3', active: false),
      offer(id: 'o4', archived: true),
    ]);
    await pump(t, api, openQueue: false, size: const Size(400, 1200), services: services, appScope: true);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    expect(find.text('2 активные'), findsOneWidget);
    expect(find.text('4,5 · 2 отзыва'), findsOneWidget);
  });

  testWidgets('hub: unreadable or absent figures leave the rows without a subtitle', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.completed, 'done1', 'Электрик'),
      namedOrder(OrderStatus.completed, 'done2', 'Сантехник'),
    ]);
    api.feedbackById['done1'] = OrderFeedback(review: OrderReview(rating: 5, comment: '', createdAt: DateTime(2026, 12, 9)));
    api.feedbackFailIds.add('done2'); // a partial average would pass for the whole one
    final services = FakeServices()..listError = Exception('down');
    await pump(t, api, openQueue: false, size: const Size(400, 1200), services: services, appScope: true);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('open-services')), findsOneWidget);
    expect(find.byKey(const Key('open-reviews')), findsOneWidget);
    expect(find.textContaining('активн'), findsNothing);
    expect(find.textContaining('отзыв', findRichText: true), findsNothing);
  });

  testWidgets('reviews: honest empty state when the server returns no reviews', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик')]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    expect(find.text('Отзывов пока нет'), findsOneWidget);
  });

  testWidgets('order detail: price snapshot, cancelled-by and partner history from the server', (t) async {
    final api = FakeApi([
      namedOrder(
        OrderStatus.cancelled,
        'cx',
        'Электрик',
        number: 'Z-100020',
        priceType: 'fixed',
        priceFrom: 8000,
        cancelledBy: 'consumer',
      ),
    ]);
    api.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: DateTime(2026, 12, 8, 9)),
      OrderEvent(
        action: 'cancel',
        fromStatus: 'pending',
        toStatus: 'cancelled',
        actorRole: 'consumer',
        at: DateTime(2026, 12, 8, 11),
      ),
    ];
    await pump(t, api, size: const Size(400, 1400));
    expect(find.textContaining('8 000 ₸'), findsOneWidget); // list row details, grouped like formatPrice
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-price')), findsOneWidget);
    expect(find.byKey(const Key('order-cancelled-card')), findsOneWidget);
    expect(find.text('Отменён клиентом'), findsWidgets);
    expect(find.text('Ход заказа'), findsOneWidget); // BZ-V3-058: inline on a cancelled order
    expect(find.byKey(const Key('history-timeline-0')), findsOneWidget);
    expect(api.calls, contains('events:cx'));
  });

  testWidgets('pending order shows the decision countdown; cancelled order shows the reason category only', (t) async {
    final deadline = CityTime.now().add(const Duration(minutes: 24));
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'fresh', 'Электрик', number: 'Z-100040', decisionDeadline: deadline),
      namedOrder(
        OrderStatus.cancelled,
        'cx2',
        'Сантехник',
        number: 'Z-100041',
        cancelledBy: 'consumer',
        cancelReasonCategory: 'changed_plans',
      ),
    ]);
    await pump(t, api, size: const Size(400, 1400));
    // list: minutes left on the pending row, structured category on the cancelled row
    expect(find.byKey(const Key('order-decision-deadline-fresh')), findsOneWidget);
    expect(find.text('24 мин'), findsOneWidget);
    expect(find.byKey(const Key('order-cancel-category-cx2')), findsOneWidget);
    expect(find.text('Причина отмены: Изменились планы'), findsWidgets);
    // pending opens the incoming screen (ref 17); its title leads to the detail with the same countdown
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('incoming-deadline')), findsOneWidget);
    await t.tap(find.byKey(const Key('incoming-details')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-decision-deadline')), findsOneWidget);
    await t.tap(
      find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)),
    ); // detail -> back to the decision, which still waits
    await t.pumpAndSettle();
    expect(find.byKey(const Key('incoming-accept')), findsOneWidget);
    expect(await t.binding.handlePopRoute(), isTrue);
    await t.pumpAndSettle();
    await t.tap(find.text('Сантехник'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-cancel-category')), findsOneWidget);
    // BZ-V3-058 card: one «Причина» label over who cancelled and the category.
    expect(find.text('Причина'), findsOneWidget);
    expect(find.text('Отменён клиентом: Изменились планы'), findsOneWidget);
  });

  testWidgets('order detail shows the masked customer name and honest mock call dialog', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.confirmed, 'call1', 'Электрик', number: 'Z-100042', customerName: 'Айгерим Н.')]);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-customer')), findsOneWidget);
    expect(find.byKey(const Key('order-call-customer')), findsOneWidget);
    await t.tap(find.byKey(const Key('order-call-customer')));
    await t.pumpAndSettle();
    expect(api.calls, contains('requestCall:call1'));
    expect(find.byKey(const Key('call-session-dialog')), findsOneWidget);
    expect(find.text('Звонок в тестовом режиме'), findsOneWidget);
    expect(find.textContaining('Звонок не соединится'), findsOneWidget);
    await t.tap(find.text('Понятно'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('call-session-dialog')), findsNothing);
  });

  testWidgets('order detail renders the injected map builder only when the order carries a point', (t) async {
    final api = FakeApi([]);
    double? seenLat;
    double? seenLng;
    Order withPoint(double? lat, double? lng) => Order(
      id: 'm1',
      status: OrderStatus.completed,
      serviceTitle: 'Электрик',
      slot: DateTime(2026, 12, 8, 10),
      street: 'Абая 10',
      apartment: '25',
      version: 1,
      serviceId: 'svc1',
      orderNumber: 'Z-300001',
      latitude: lat,
      longitude: lng,
    );
    Future<void> pumpDetail(Order order) => t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrderScreen(
          order: order,
          api: api,
          orderMapBuilder: (context, lat, lng) {
            seenLat = lat;
            seenLng = lng;
            return Container(key: const Key('fake-order-map'), color: const Color(0xFFEEEEEE));
          },
        ),
      ),
    );

    await pumpDetail(withPoint(43.24, 76.89));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-map')), findsOneWidget);
    expect(find.byKey(const Key('fake-order-map')), findsOneWidget);
    expect(seenLat, 43.24);
    expect(seenLng, 76.89);
  });

  testWidgets('order detail without a stored point renders no map section', (t) async {
    final api = FakeApi([]);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrderScreen(
          order: Order(
            id: 'm2',
            status: OrderStatus.confirmed,
            serviceTitle: 'Электрик',
            slot: DateTime(2026, 12, 8, 10),
            street: 'Абая 10',
            apartment: '25',
            version: 1,
            serviceId: 'svc1',
            orderNumber: 'Z-300002',
          ),
          api: api,
          orderMapBuilder: (context, lat, lng) => Container(key: const Key('fake-order-map')),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-map')), findsNothing);
    expect(find.byKey(const Key('fake-order-map')), findsNothing);
  });

  testWidgets('reviews screen lays out at 320 dp / 200% text in dark theme', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010')]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(
        rating: 5,
        comment: 'Очень длинный комментарий отзыва клиента для проверки переноса текста',
        createdAt: DateTime(2026, 12, 9, 12),
      ),
    );
    await pump(t, api, openQueue: false, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('open-reviews')),
      100,
      scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first,
    );
    await t.ensureVisible(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('review-card-done1')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
