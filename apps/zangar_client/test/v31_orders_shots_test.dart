// Opt-in V3.1 captures of the order screens (see support/shot.dart); skipped in the normal run.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/orders/orders_models.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support/shot.dart';
import 'support/stars.dart';

const _lines = [
  EstimateLineData(id: 'l1', title: 'Замена смесителя', amount: 8000, status: 'proposed', note: null, extra: false),
  EstimateLineData(id: 'l2', title: 'Замена подводки', amount: 1500, status: 'proposed', note: null, extra: true),
];

List<FakeOrder> _orders() => [
      FakeOrder('p1', number: 'Z-100042', title: 'Замена смесителя'),
      FakeOrder('a1', number: 'Z-100043', status: BookingStatus.enRoute, master: 'Ерлан Садыков', title: 'Замена розеток', events: ['create', 'confirm', 'assign', 'depart']),
      FakeOrder('e1', number: 'Z-100044', status: BookingStatus.inProgress, master: 'Ерлан Садыков', title: 'Замена смесителя', events: ['create', 'confirm', 'estimate_proposed'])..estimateLines = _lines,
      completedOrder('c1'),
      completedOrder('c2', reviewed: true),
      FakeOrder('x1', number: 'Z-100009', status: BookingStatus.cancelled, cancelReason: 'Передумал', events: ['create', 'cancel']),
    ];

void main() {
  testWidgets('order captures', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: shotLogical, orders: FakeOrdersApi(_orders()), wrap: (app) => RepaintBoundary(key: key, child: app));
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    Future<void> back() async {
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
    }

    await shotOf(t, key, 'list-active');
    for (final id in ['p1', 'a1', 'e1']) {
      await tapKey(t, 'order-card-$id');
      await shotOf(t, key, 'hub-$id');
      if (id == 'e1') {
        await tapKey(t, 'history-estimate');
        await shotOf(t, key, 'estimate');
        await tapKey(t, 'estimate-reject-l1');
        await shotOf(t, key, 'decline-price');
        await tapKey(t, 'estimate-reject-no');
        await back();
      }
      if (id == 'p1') {
        await tapKey(t, 'history-manage');
        await shotOf(t, key, 'manage');
        await tapKey(t, 'manage-cancel');
        await shotOf(t, key, 'cancel');
        await tapKey(t, 'cancel-keep');
        await tapKey(t, 'history-manage');
        await tapKey(t, 'manage-reschedule');
        await shotOf(t, key, 'reschedule');
        await t.binding.handlePopRoute();
        await pause(t);
      }
      await back();
    }
    await tapKey(t, 'orders-tab-completed');
    await shotOf(t, key, 'list-completed');
    for (final id in ['c1', 'c2']) {
      await tapKey(t, 'order-card-$id');
      await shotOf(t, key, 'hub-$id');
      if (id == 'c1') {
        await tapKey(t, 'history-events');
        await shotOf(t, key, 'timeline');
        await back();
      }
      await back();
    }
    await tapKey(t, 'orders-tab-cancelled');
    await shotOf(t, key, 'list-cancelled');
    await tapKey(t, 'order-card-x1');
    await shotOf(t, key, 'hub-x1');
    await back();
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'order-rate-c1');
    await t.tap(star(4));
    await t.pump();
    await shotOf(t, key, 'review');
    await t.tap(find.text('Отправить отзыв'));
    await pause(t);
    await shotOf(t, key, 'review-sent');
  });

  testWidgets('orders empty capture', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: shotLogical, orders: FakeOrdersApi([]), wrap: (app) => RepaintBoundary(key: key, child: app));
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.runAsync(() => precacheImage(const AssetImage('assets/orders/empty.png'), key.currentContext!));
    await shotOf(t, key, 'list-empty');
  });
}
