import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_controller.dart';
import 'package:zangar_client/orders/master_location.dart';
import 'package:zangar_client/realtime/realtime_client.dart';
import 'package:zangar_client/shell/notification_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'notifications_test.dart' show FakeNotifications, note;
import 'orders_fakes.dart';
import 'realtime_fakes.dart';
import 'support.dart';

class LocatedOrdersApi extends FakeOrdersApi implements MasterLocationApi {
  LocatedOrdersApi(super.orders);
  MasterLocation location = const MasterLocation(sharing: false);
  int locationCalls = 0;

  @override
  Future<MasterLocation> masterLocation(String orderId) async {
    locationCalls++;
    return location;
  }
}

const shared = MasterLocation(sharing: true, latitude: 43.25, longitude: 76.91, recordedAt: '2026-12-07T13:45:00+05:00');

Future<(Harness, FakeRealtime, LocatedOrdersApi)> ordersTab(WidgetTester t, List<FakeOrder> orders, {NotificationCenter? notifications}) async {
  final realtime = FakeRealtime();
  final api = LocatedOrdersApi(orders);
  final h = await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api, notifications: notifications, realtime: realtime.client);
  await t.tap(find.byKey(const Key('tab-requests')));
  await pause(t);
  return (h, realtime, api);
}

void main() {
  test('no client without a service URL; a locked or signed-out session gives no token', () async {
    final h = Harness();
    expect(createRealtimeClient(serviceUrl: '', session: h.session), isNull);
    final client = createRealtimeClient(serviceUrl: 'https://api.example', session: h.session)!;
    expect(client.config.socketUrl.scheme, 'wss');
    expect(client.config.replayUrl.path, '/api/v1/realtime/events');
    await expectLater(client.config.token!(forceRefresh: false), throwsA(anything));
  });

  test('a signal during a feed read asks once more; an answer after sign-out is dropped', () async {
    final api = _GatedFeed([note(1)]);
    final center = NotificationCenter(remote: api);
    final first = center.load();
    await center.load();
    api.gate.complete();
    await first;
    expect(api.calls, 2);

    api.gate = Completer<void>();
    final late = center.load();
    center.clear();
    api.gate.complete();
    await late;
    expect(center.items, isEmpty);
  });

  test('a silent Home re-read keeps the data and raises no error', () async {
    final backend = FakeBackend(services: [electrician]);
    final home = HomeController(backend);
    await home.refreshSilently();
    expect(backend.homeLoads, 0); // nothing shown yet: nothing to re-read
    await home.load('ru');
    backend.homeError = Exception('offline');
    await home.refreshSilently();
    expect(home.data, isNotNull);
    expect(home.error, isNull);
    expect(home.loading, isFalse);
  });

  testWidgets('connects only for a signed-in account and disconnects on sign-out', (t) async {
    final realtime = FakeRealtime();
    final h = await signedIn(t, FakeBackend(services: [electrician]),
        openServices: false, realtime: realtime.client, beforeSignIn: () async => expect(realtime.sockets, isEmpty));
    expect(realtime.client.isStarted, isTrue);
    expect(realtime.sockets, hasLength(1));
    await h.controller.logout();
    await pause(t);
    expect(realtime.client.isStarted, isFalse);
    expect(realtime.sockets.single.closed, isTrue);
  });

  testWidgets('the orders list, the open order and the notification feed follow signals', (t) async {
    final feed = FakeNotifications([]);
    final order = FakeOrder('a1', number: 'ZG-1', status: BookingStatus.pending);
    final center = NotificationCenter(remote: feed);
    final (_, realtime, _) = await ordersTab(t, [order], notifications: center);
    expect(find.text('Ожидает подтверждения'), findsOneWidget);

    order.status = BookingStatus.enRoute;
    feed.items = [note(1)];
    await realtime.signal(t, 'order', booking: 'a1');
    expect(find.text('Ожидает подтверждения'), findsNothing);
    expect(find.text('Мастер в пути'), findsWidgets);
    expect(find.byKey(const Key('orders-skeleton')), findsNothing);
    expect(center.unread, 1);

    await t.tap(find.byKey(const Key('order-card-a1')));
    await pause(t);
    order.status = BookingStatus.cancelled;
    order.events.add('cancel');
    await realtime.signal(t, 'order', booking: 'a1');
    expect(find.byKey(const Key('history-manage')), findsNothing);
  });

  testWidgets('the position card exists only on the way and while shared, and follows the location topic', (t) async {
    final order = FakeOrder('a1', status: BookingStatus.enRoute, master: 'Ерлан С.');
    final (_, realtime, api) = await ordersTab(t, [order]);
    await t.tap(find.byKey(const Key('order-card-a1')));
    await pause(t);
    const card = Key('history-master-location');
    expect(find.byKey(card), findsNothing);

    api.location = shared;
    await realtime.signal(t, 'location', booking: 'a1');
    expect(find.byKey(card), findsOneWidget);
    expect(find.text('Местоположение обновлено в 13:45'), findsOneWidget);
    expect(find.descendant(of: find.byKey(card), matching: find.byKey(const Key('map-show'))), findsOneWidget);

    final calls = api.locationCalls;
    await realtime.signal(t, 'location', booking: 'other');
    expect(api.locationCalls, calls);

    order.status = BookingStatus.arrived;
    await realtime.signal(t, 'order', booking: 'a1');
    expect(find.byKey(card), findsNothing);
  });

  testWidgets('guests never connect', (t) async {
    final realtime = FakeRealtime();
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, realtime: realtime.client, beforeSignIn: () async {
      await t.pump(const Duration(seconds: 1));
      expect(realtime.client.isStarted, isFalse);
      expect(realtime.sockets, isEmpty);
    });
  });
}

class _GatedFeed extends FakeNotifications {
  _GatedFeed(super.items);
  Completer<void> gate = Completer<void>();
  int calls = 0;

  @override
  Future<NotificationFeed> notifications() async {
    calls++;
    await gate.future;
    return super.notifications();
  }
}
