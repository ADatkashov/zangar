import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';

void main() {
  testWidgets('overview shows real request totals and opens the existing order', (t) async {
    final api = FakeApi([
      order(OrderStatus.pending, id: 'new', title: 'Замена смесителя', number: 'Z-100001'),
      order(OrderStatus.confirmed, id: 'active', title: 'Установка розетки', number: 'Z-100002'),
      order(OrderStatus.completed, id: 'done', title: 'Покраска стен', number: 'Z-100003'),
      order(OrderStatus.cancelled, id: 'cancelled', title: 'Уборка', number: 'Z-100004'),
    ]);
    api.financeData = const PartnerFinance(
      currency: 'KZT',
      todayRevenueTenge: 156000,
      totalPayableTenge: 156000,
      succeededPayments: 3,
      refundedTenge: 0,
    );
    await pump(t, api, openQueue: false);
    for (final (key, count) in [('kpi-new', '1'), ('kpi-no-master', '1'), ('kpi-in-work', '0')]) {
      expect(t.widget<Text>(find.byKey(Key(key))).data, count, reason: key);
    }
    expect(find.text('Оплачено'), findsOneWidget);
    expect(find.text('156\u00A0000 ₸'), findsOneWidget); // formatPrice groups with NBSP
    final pendingOrder = find.byKey(const Key('overview-order-new'));
    await t.scrollUntilVisible(pendingOrder, 100);
    await t.pumpAndSettle();
    await t.tap(pendingOrder);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('incoming-accept')), findsOneWidget);
    api.orders = [];
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)));
    await t.pumpAndSettle();
    expect(find.text('Всё под контролем'), findsOneWidget);
  });

  testWidgets('Today rows name the street, not the price', (t) async {
    final api = FakeApi([
      Order(id: 'today', status: OrderStatus.confirmed, serviceTitle: 'Монтаж люстры', slot: CityTime.now(), street: 'Абая 10', apartment: '25', note: '', version: 1, priceType: 'fixed', priceFrom: 8000),
    ]);
    await pump(t, api, openQueue: false);
    final row = find.byKey(const Key('order-today'));
    await t.scrollUntilVisible(row, 100);
    expect(find.descendant(of: row, matching: find.textContaining(api.orders.single.street)), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('₸')), findsNothing);
  });

  testWidgets('home: the request is accepted on the card; search lists matches with a count and clears', (t) async {
    final api = FakeApi([order(OrderStatus.pending, id: 'new', title: 'Замена смесителя', number: 'Z-100001')]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('overview-accept')));
    await t.pumpAndSettle();
    expect(api.calls, contains('confirm:new'));

    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('orders-search')), 'электр');
    await t.pumpAndSettle();
    expect(find.text('Найдено: 1'), findsOneWidget);
    await t.tap(find.byKey(const Key('orders-search-clear')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-found')), findsNothing);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang, dark, 320dp at 200% text: no overflow on home and notifications', (t) async {
      final api = FakeApi([
        order(OrderStatus.pending, id: 'new'),
        order(OrderStatus.pending, id: 'more'),
        order(OrderStatus.confirmed, id: 'free'),
      ])..feedData = Feed(unread: 1, items: [FeedItem(id: 1, bookingId: 'new', orderNumber: 'HS-1', serviceTitle: 'Электрик', action: 'create', status: 'pending', at: DateTime(2026, 12, 8, 10), read: false)]);
      await pump(t, api, openQueue: false, size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, 3000));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-notifications')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('team: add a specialist, switch the shift, a refusal because of live jobs is explained', (t) async {
    final api = FakeApi([]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('add-specialist')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(find.text('Укажите имя.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-name')), 'Новый мастер');
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('addSpecialist:Новый мастер'));
    expect(find.text('Новый мастер'), findsOneWidget);
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-name')), findsOneWidget); // the card opens the employee profile
    await t.tap(find.byKey(const Key('employee-edit')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-available')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-available')));
    await t.pump();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('updateSpecialist:sp1:Ерлан:true:false'));
    expect(find.text('Не на смене'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)));
    await t.pumpAndSettle();
    api.updateError = const OrdersApiException(409, 'has_live_jobs');
    await t.tap(find.byKey(const Key('specialist-sp2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('deactivation-blocked')), findsOneWidget);
    await t.tap(find.byKey(const Key('biz-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-error')), findsOneWidget);
    expect(find.textContaining('текущие заказы'), findsWidgets);
  });

  testWidgets('schedule: default Mon-Fri is only stored on save; a day off is dropped', (t) async {
    final api = FakeApi([]);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-calendar')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('calendar-hours')));
    await t.tap(find.byKey(const Key('calendar-hours')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('day-on-5')));
    await t.pump();
    await t.tap(find.byKey(const Key('schedule-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('saveSchedule:1@09:00-18:00,2@09:00-18:00,3@09:00-18:00,4@09:00-18:00'));
    expect(find.text('График сохранён.'), findsOneWidget);
  });

  testWidgets('notifications tab lists server events; only «Прочитать все» marks them read', (t) async {
    final api = FakeApi([])
      ..feedData = Feed(
        unread: 1,
        items: [
          FeedItem(
            id: 1,
            bookingId: 'o1',
            serviceTitle: 'Электрик',
            action: 'create',
            status: 'pending',
            at: DateTime(2026, 12, 8, 10),
            read: false,
          ),
        ],
      );
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-notifications')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
    expect(find.text('Новый заказ'), findsOneWidget);
    expect(find.text('Электрик · 10:00'), findsOneWidget);
    expect(find.byKey(const Key('notification-unread-1')), findsNothing);
    expect(api.feedRead, isFalse);
    api.feedData = Feed(unread: 0, items: api.feedData.items);
    await t.tap(find.byKey(const Key('notifications-mark-all')));
    await t.pumpAndSettle();
    expect(api.feedRead, isTrue);
    expect(find.byKey(const Key('notifications-mark-all')), findsNothing);
    await t.tap(find.byKey(const Key('ntf-filter-company')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications-empty')), findsOneWidget); // no company-category source in the feed
    await t.tap(find.byKey(const Key('ntf-filter-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
  });

  testWidgets('notifications with an order number put it in the title; a client confirmation says so', (t) async {
    FeedItem item(int id, String action, String number) => FeedItem(
      id: id,
      bookingId: 'o$id',
      orderNumber: number,
      serviceTitle: 'Электрик',
      action: action,
      status: 'pending',
      at: DateTime(2026, 12, 8, 10),
      read: true,
    );
    final api = FakeApi([])..feedData = Feed(unread: 0, items: [item(1, 'create', 'HS-1'), item(2, 'completion_confirmed', 'HS-2')]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-notifications')));
    await t.pumpAndSettle();
    expect(find.text('Новый заказ'), findsOneWidget);
    expect(find.text('№HS-1 · Электрик · 10:00'), findsOneWidget);
    expect(find.text('Клиент подтвердил выполнение'), findsOneWidget);
    expect(find.text('№HS-2 · Электрик · 10:00'), findsOneWidget);
  });

  testWidgets('team tab lists specialists without a Pro line; empty state is explicit', (t) async {
    final api = FakeApi([], team: [erlan, aida]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    expect(find.text('Ерлан'), findsOneWidget);
    // BZ-V3-070: the Pro link state lives on the employee profile, not on the row.
    expect(find.text('В ZANGAR Pro'), findsNothing);
    expect(find.text('Не подключён'), findsNothing);
    final none = FakeApi([], team: []);
    await pump(t, none);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('team-empty')), findsOneWidget);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang, dark, 320dp at 200% text: no overflow on queue, order, assignment and team', (t) async {
      final api = FakeApi([order(OrderStatus.confirmed, sp: 'sp1')]);
      await pump(t, api, size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(find.text('Электрик'), 100, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
      await t.pumpAndSettle();
      await t.tap(find.text('Электрик'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final assign = find.byKey(const Key('action-assign'));
      expect(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)), findsOneWidget);
      await t.scrollUntilVisible(assign, 100);
      await t.ensureVisible(assign);
      await t.pumpAndSettle();
      await t.tap(assign);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pick-confirm')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('pick-cancel')));
      await t.pumpAndSettle();
      await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-team')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
