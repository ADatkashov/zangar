// Regressions of defects found by the client audit of 2026-12-30.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/beauty/push_fan_out.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/address_book.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/payments/payment_widgets.dart' show openPaymentDispute;
import 'package:zangar_client/ui/components.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_push/zangar_push.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show reveal, start, tapKey;
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show openHistory, openOrders;
import 'shell_test.dart' show tapTab;

/// Holds the answer of every request whose path ends with [hold] until [release].
class SlowBeauty extends FakeBeauty {
  String? hold;
  Completer<void>? _gate;

  @override
  Future<http.Response> send(http.BaseRequest Function() build) async {
    final path = hold;
    if (path != null && build().url.path.endsWith(path)) await (_gate ??= Completer<void>()).future;
    return super.send(build);
  }

  void release() {
    hold = null;
    _gate?.complete();
    _gate = null;
  }
}

class SlowAddresses implements AddressApi {
  final answer = Completer<List<SavedAddress>>();
  @override
  Future<List<SavedAddress>> listAddresses() => answer.future;
  @override
  Future<void> putAddress(SavedAddress a) async {}
  @override
  Future<void> deleteAddress(String id) async {}
}

Future<SlowBeauty> openVisit(WidgetTester t) async {
  final beauty = SlowBeauty()..appointments = [appointment()];
  await start(t, beauty);
  await tapKey(t, 'tab-requests');
  await tapKey(t, 'beauty-order-a1');
  return beauty;
}

/// While a request is held a spinner keeps animating, and settling would run past the request timeout: pump by hand.
Future<void> tapHeld(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pump(const Duration(seconds: 1));
}

Future<void> back(WidgetTester t) async {
  await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
  await t.pump(const Duration(seconds: 1));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  test('addresses answered after sign-out do not come back', () async {
    final server = SlowAddresses();
    final store = InMemoryStore();
    final book = AddressBook(store: store, remote: server);
    final sync = book.sync();
    await book.clear();
    server.answer.complete([const SavedAddress(id: '1', label: '', street: 'Секрет 1', apartment: '')]);
    await sync;
    expect(book.items, isEmpty);
    expect(await store.read(AddressBook.storeKey), isNull);
    expect(book.syncing, isFalse);
  });

  testWidgets('a sleeping second push service delays neither registration nor the revoke of the first', (t) async {
    final wake = Completer<void>();
    final primary = <String>[];
    final api = FanOutPushApi(
      baseUrl: 'http://home.test',
      send: (build) async {
        primary.add(build().method);
        return http.Response('', 204);
      },
      secondary: PushApi(
        baseUrl: 'http://beauty.test',
        send: (build) async {
          await wake.future;
          return http.Response('', 204);
        },
      ),
    );
    var registered = false;
    unawaited(api.register(app: PushApp.client, installationId: 'i', token: 'k', locale: 'ru').then((_) => registered = true));
    await t.pump();
    expect(registered, isTrue);
    unawaited(api.revoke(app: PushApp.client, installationId: 'i'));
    await t.pump();
    expect(primary, ['PUT', 'DELETE']);
    wake.complete();
    await t.pump(const Duration(minutes: 3));
  });

  testWidgets('Back while a reschedule is being sent closes one screen only', (t) async {
    final beauty = await openVisit(t);
    await reveal(t, 'appointment-page', 'appointment-reschedule');
    await tapKey(t, 'appointment-reschedule');
    await tapKey(t, 'slot-17:00');
    beauty.hold = '/reschedule';
    await tapHeld(t, 'reschedule-confirm');
    await back(t);
    beauty.release();
    await pause(t);
    expect(find.byKey(const Key('appointment-page')), findsOneWidget);
    expect(find.byKey(const Key('reschedule-confirm')), findsNothing);
    expect(beauty.appointments.single['slotStart'], '2026-12-05T17:00:00+05:00');
    expect(t.takeException(), isNull);
  });

  testWidgets('leaving a visit while it is being cancelled still updates the visits', (t) async {
    final beauty = await openVisit(t);
    await reveal(t, 'appointment-page', 'appointment-cancel');
    await tapKey(t, 'appointment-cancel');
    beauty.hold = '/cancel';
    await tapHeld(t, 'cancel-yes');
    await back(t);
    final reads = beauty.count('GET', '/consumer/appointments');
    beauty.release();
    await pause(t);
    expect(t.takeException(), isNull);
    expect(beauty.count('GET', '/consumer/appointments'), greaterThan(reads));
  });

  testWidgets('an open visit follows a newer version read by the app', (t) async {
    final beauty = SlowBeauty()..appointments = [appointment(status: 'pending')];
    final module = beauty.module();
    await signedIn(t, BeautyEnabledBackend(), openServices: false, modules: [module], orders: FakeOrdersApi([]));
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'beauty-order-a1');
    final reads = beauty.count('GET', '/consumer/appointments/a1');
    beauty.appointments = [appointment()..['version'] = 4];
    unawaited(module.store.loadAppointments()); // what a tapped push or a resumed app does
    await pause(t);
    expect(beauty.count('GET', '/consumer/appointments/a1'), reads + 1);
  });

  testWidgets('the selected time chip stays readable in the dark theme', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: zangarDarkTheme(),
      home: Scaffold(body: TimeSlotChip(label: '16:00', selected: true, available: true, busyLabel: 'busy', onTap: () {})),
    ));
    final text = t.widget<Text>(find.text('16:00')).style!.color!;
    final fill = (t.widget<Container>(find.ancestor(of: find.text('16:00'), matching: find.byType(Container)).first).decoration! as BoxDecoration).color!;
    final l = [text.computeLuminance(), fill.computeLuminance()]..sort();
    expect((l[1] + 0.05) / (l[0] + 0.05), greaterThanOrEqualTo(4.5));
  });

  testWidgets('the history shows an auto-decline and a revised estimate', (t) async {
    await openOrders(t, [FakeOrder('h3', status: BookingStatus.declined, events: ['create', 'estimate_revised', 'auto_decline'])]);
    await tapKey(t, 'orders-tab-cancelled');
    await openHistory(t, 'h3');
    expect(find.text('Смета изменена'), findsOneWidget);
    expect(find.text('Заявка отклонена: исполнитель не ответил вовремя'), findsOneWidget);
  });

  testWidgets('a screen opened over a reschedule in flight stays; the finished reschedule is gone beneath it', (t) async {
    final beauty = await openVisit(t);
    await reveal(t, 'appointment-page', 'appointment-reschedule');
    await tapKey(t, 'appointment-reschedule');
    await tapKey(t, 'slot-17:00');
    beauty.hold = '/reschedule';
    await tapHeld(t, 'reschedule-confirm');
    final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(key: Key('covering')))));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    beauty.release();
    await pause(t);
    expect(find.byKey(const Key('covering')), findsOneWidget);
    await back(t);
    await pause(t);
    expect(find.byKey(const Key('reschedule-confirm')), findsNothing);
    expect(find.byKey(const Key('appointment-page')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a feed signal during a slow payment claim does not throw its answer away', (t) async {
    final beauty = SlowBeauty()
      ..appointments = [appointment(status: 'completed', start: '2026-12-02T14:00:00+05:00')]
      ..payment = {'appointmentId': 'a1', 'status': 'created', 'method': 'transfer', 'amountTenge': 6000, 'rejectionReason': null};
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'beauty-order-a1');
    await reveal(t, 'appointment-page', 'payment-claim');
    beauty.hold = '/payment/claim';
    await tapHeld(t, 'payment-claim');
    beauty.signals = [
      {'id': 9, 'topic': 'payment', 'action': 'update', 'appointmentId': 'a1', 'occurredAt': '2026-12-03T07:00:00+05:00'}
    ];
    await t.pump(const Duration(seconds: 21));
    await t.pump(const Duration(seconds: 1));
    beauty.release();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payment-processing')), findsOneWidget);
    expect(beauty.count('POST', '/consumer/appointments/a1/payment/claim'), 1);
  });

  testWidgets('a street typed by hand does not keep the map point of the old street', (t) async {
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
    await tapTab(t, 'tab-profile');
    final book = ShellScope.of(t.element(find.byKey(const Key('profile-list')))).addresses;
    await book.save(label: '', street: 'ул. Абая 1', latitude: 43.2, longitude: 76.9);
    await t.tap(find.byKey(const Key('menu-addresses')));
    await pause(t);
    await t.tap(find.byKey(Key('address-${book.items.single.id}')));
    await pause(t);
    await t.enterText(find.byKey(const Key('address-street')), 'ул. Сатпаева 45');
    await t.tap(find.byKey(const Key('address-save')));
    await pause(t);
    expect(book.items.single.street, 'ул. Сатпаева 45');
    expect(book.items.single.latitude, isNull);
    expect(book.items.single.longitude, isNull);
  });

  testWidgets('a second dispute is not reported as sent: the form stays with the text', (t) async {
    final backend = FakeBackend(services: [electrician])..disputeError = const BookingApiException(409, 'dispute_open', null);
    await signedIn(t, backend, openServices: false);
    final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(openPaymentDispute(navigator.context, 'b1'));
    await pause(t);
    await t.enterText(find.byType(TextField), 'Списали дважды');
    await t.ensureVisible(find.byKey(const Key('fb-dispute-submit')));
    await t.tap(find.byKey(const Key('fb-dispute-submit')));
    await pause(t);
    expect(backend.openedDisputes, hasLength(1));
    expect(find.text('Списали дважды'), findsOneWidget);
    expect(find.text('По заказу уже есть обращение на рассмотрении.'), findsOneWidget);
  });

  testWidgets('an address over the limit stays in the form with the reason', (t) async {
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
    await tapTab(t, 'tab-profile');
    final book = ShellScope.of(t.element(find.byKey(const Key('profile-list')))).addresses;
    await t.tap(find.byKey(const Key('menu-addresses')));
    await pause(t);
    await t.tap(find.byKey(const Key('add-address')));
    await pause(t);
    // The list filled up (another device) while the form was open.
    for (var i = 0; i < AddressBook.maxAddresses; i++) {
      await book.save(label: '', street: 'ул. $i');
    }
    await t.enterText(find.byKey(const Key('address-street')), 'ул. Новая 1');
    await t.tap(find.byKey(const Key('address-save')));
    await pause(t);
    expect(find.byKey(const Key('address-limit')), findsOneWidget);
    expect(find.text('ул. Новая 1'), findsOneWidget);
  });
}
