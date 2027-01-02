// V3.1 captures of the remaining screens: Beauty visit states and notices, the guest Orders tab, Home loading and
// errors, a missing order (synthetic data, opt-in: see test/support/shot.dart).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/booking/booking_transport.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show reveal, start, tapKey;
import 'package:zangar_client/shell/offline_screen.dart';
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'support.dart' show Harness;
import 'support/shell_steps.dart' show tapOnHome;
import 'support/shot.dart';

const _size = Size(390, 844);
const _done = '2026-12-02T14:00:00+05:00';

/// The home screen that has not answered yet.
class _SlowHome extends FakeBackend {
  _SlowHome() : super(services: [electrician]);

  @override
  Future<HomeData> home(String lang) => Completer<HomeData>().future;
}

void main() {
  Future<GlobalKey> prepare(WidgetTester t) async {
    await loadShotFonts();
    phoneChrome(t);
    return GlobalKey();
  }

  Widget Function(Widget) boundary(GlobalKey key) => (app) => RepaintBoundary(key: key, child: app);

  Future<GlobalKey> visit(WidgetTester t, FakeBeauty beauty, {bool completed = false}) async {
    final key = await prepare(t);
    await start(t, beauty, size: _size, wrap: boundary(key));
    await tapKey(t, 'tab-requests');
    if (completed) await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'beauty-order-a1');
    return key;
  }

  testWidgets('cancel dialog', skip: !shotsEnabled, (t) async {
    final key = await visit(t, FakeBeauty()..appointments = [appointment()]);
    await reveal(t, 'appointment-page', 'appointment-cancel');
    await tapKey(t, 'appointment-cancel');
    await shotOf(t, key, 'beauty-cancel');
  });

  testWidgets('payment to choose', skip: !shotsEnabled, (t) async {
    final beauty = FakeBeauty()..appointments = [appointment(status: 'completed', start: _done)];
    final key = await visit(t, beauty, completed: true);
    await shotOf(t, key, 'beauty-pay-choose');
    await reveal(t, 'appointment-page', 'pay-cash');
    await tapKey(t, 'pay-cash');
    await shotOf(t, key, 'beauty-pay-chosen');
  });

  testWidgets('payment disputed', skip: !shotsEnabled, (t) async {
    final beauty = FakeBeauty()
      ..appointments = [appointment(status: 'completed', start: _done)]
      ..payment = {'appointmentId': 'a1', 'status': 'disputed', 'method': 'cash', 'amountTenge': 6000, 'rejectionReason': 'Деньги не поступили'};
    final key = await visit(t, beauty, completed: true);
    await shotOf(t, key, 'beauty-pay-disputed');
  });

  testWidgets('own review', skip: !shotsEnabled, (t) async {
    final beauty = FakeBeauty()
      ..appointments = [appointment(status: 'completed', start: _done, reviewed: true)]
      ..ownReview = {'rating': 4, 'comment': 'Отличный мастер', 'serviceTitle': 'Женская стрижка', 'specialistName': 'Дана', 'published': false, 'createdAt': '2026-12-02T17:00:00+05:00'};
    final key = await visit(t, beauty, completed: true);
    await reveal(t, 'appointment-page', 'own-review');
    await shotOf(t, key, 'beauty-own-review');
  });

  testWidgets('beauty notifications', skip: !shotsEnabled, (t) async {
    Map<String, dynamic> notice(int id, String action, String status) =>
        {'id': id, 'appointmentId': 'a1', 'appointmentNumber': 'BK-101', 'serviceTitle': 'Женская стрижка', 'action': action, 'status': status, 'at': '2026-12-03T0$id:00:00+05:00', 'read': false, 'detail': null};
    final key = await prepare(t);
    final beauty = FakeBeauty()
      ..appointments = [appointment()]
      ..notices = [notice(7, 'confirm', 'confirmed'), notice(6, 'price_propose', 'completed')];
    await start(t, beauty, size: _size, wrap: boundary(key));
    await tapKey(t, 'open-notifications');
    await shotOf(t, key, 'beauty-notifications');
  });

  testWidgets('guest orders', skip: !shotsEnabled, (t) async {
    final key = await prepare(t);
    final h = Harness();
    t.view.physicalSize = _size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(boundary(key)(ZangarApp(controller: h.controller, catalog: FakeBackend(services: [electrician]), api: FakeBackend(services: [electrician]), orders: FakeOrdersApi([]), ordersPoll: Duration.zero)));
    await h.controller.bootstrap();
    await t.pumpAndSettle();
    await shotOf(t, key, 'home-guest');
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await shotOf(t, key, 'orders-guest');
  });

  for (final name in ['home-error', 'home-offline']) {
    testWidgets(name, skip: !shotsEnabled, (t) async {
      final key = await prepare(t);
      final backend = FakeBackend(services: [electrician])..homeError = const BookingApiException(500, 'internal');
      await signedIn(t, backend, openServices: false, size: _size, wrap: boundary(key));
      if (name == 'home-offline') {
        // The connection drops: the next read fails in transport and the screen is covered.
        backend.homeError = Exception('offline');
        await t.tap(find.byKey(const Key('home-retry')));
        await pause(t);
        await t.runAsync(() => precacheImage(const AssetImage('assets/offline/art.png'), t.element(find.byType(OfflineScreen))));
        await t.pumpAndSettle();
      }
      await shotOf(t, key, name);
    });
  }

  testWidgets('home loading', skip: !shotsEnabled, (t) async {
    final key = await prepare(t);
    await signedIn(t, _SlowHome(), openServices: false, size: _size, wrap: boundary(key));
    await shotOf(t, key, 'home-loading', settle: false);
  });

  testWidgets('category page', skip: !shotsEnabled, (t) async {
    final key = await prepare(t);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: _size, wrap: boundary(key));
    await tapOnHome(t, 'category-tile-k1');
    await pause(t);
    await shotOf(t, key, 'category-page');
  });

  testWidgets('order not found', skip: !shotsEnabled, (t) async {
    final key = await prepare(t);
    final api = FakeOrdersApi([FakeOrder('m1')]);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: _size, wrap: boundary(key), orders: api);
    await tapKey(t, 'tab-requests');
    api.detailError = const BookingApiException(404, 'booking_not_found');
    await tapKey(t, 'order-card-m1');
    await shotOf(t, key, 'order-not-found');
  });
}
