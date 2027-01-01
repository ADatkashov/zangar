// A1: the customer's dispute on an order in progress.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/notification_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'notifications_test.dart' show FakeNotifications;
import 'orders_fakes.dart';
import 'orders_test.dart' show reveal, tapKey;
import 'package:zangar_client/orders/orders_models.dart' show EstimateLineData;
import 'threads_test.dart' show FakeThreadsApi;

FakeOrder working(String id, {bool open = false, String? status, List<String>? events, Set<String> control = const {}, List<String> more = const []}) => FakeOrder(
      id,
      status: BookingStatus.inProgress,
      master: 'Ерлан С.',
      disputeOpen: open,
      disputeStatus: status,
      controlEvents: control,
      events: events ?? ['create', 'confirm', 'assign', 'accept', 'depart', 'arrive', 'start', ...more],
    );

Dispute report(String openedBy, {DisputeStatus status = DisputeStatus.open, String? resolution}) =>
    Dispute(id: 'd1', reason: DisputeReason.price, description: 'Сумма выше.', status: status, resolution: resolution, openedBy: openedBy);

Future<FakeBackend> openOrder(WidgetTester t, FakeOrder order, {Dispute? dispute, Object? error}) async {
  final backend = FakeBackend(services: [electrician])..disputeError = error;
  if (dispute != null) backend.disputeList.add(dispute);
  await signedIn(t, backend, openServices: false, threads: FakeThreadsApi(), orders: FakeOrdersApi([order]));
  await t.tap(find.byKey(const Key('tab-requests')));
  await pause(t);
  if (order.status == BookingStatus.completed) await tapKey(t, 'orders-tab-completed');
  await tapKey(t, 'order-card-${order.id}');
  return backend;
}

Future<void> send(WidgetTester t) async {
  await t.enterText(find.byKey(const Key('fb-description')), 'Итоговая сумма выше');
  await tapKey(t, 'fb-dispute-submit');
}

void main() {
  testWidgets('an order in progress offers a dispute and sends it with the price reason', (t) async {
    final backend = await openOrder(t, working('p1'));
    await tapKey(t, 'history-dispute');
    expect(find.textContaining('Заказ останется в работе'), findsOneWidget);
    await send(t);
    expect(backend.openedDisputes, ['price:Итоговая сумма выше']);
    expect(find.byKey(const Key('fb-description')), findsNothing);
  });

  testWidgets('a waiting estimate still offers the dispute', (t) async {
    final order = working('p1', more: ['estimate_proposed'])
      ..estimateLines = const [EstimateLineData(id: 'l1', title: 'Замена смесителя', amount: 9500, status: 'proposed', note: null, extra: false)];
    await openOrder(t, order);
    expect(find.byKey(const Key('history-estimate')), findsOneWidget);
    await reveal(t, 'history-dispute');
    expect(find.text('Не согласны с суммой или работой'), findsOneWidget);
  });

  testWidgets('409 dispute_open keeps the text and says there is already a report', (t) async {
    await openOrder(t, working('p1'), error: const BookingApiException(409, 'dispute_open'));
    await tapKey(t, 'history-dispute');
    await send(t);
    expect(find.text('По заказу уже есть обращение на рассмотрении.'), findsOneWidget);
    expect(find.text('Итоговая сумма выше'), findsOneWidget);
  });

  testWidgets('a report of the company cannot be withdrawn', (t) async {
    await openOrder(t, working('p1', open: true), dispute: report('business'));
    expect(find.text('Партнёр открыл спор'), findsOneWidget);
    expect(find.byKey(const Key('history-dispute')), findsNothing);
    await tapKey(t, 'history-dispute-row');
    expect(find.byKey(const Key('dispute-description-author')), findsOneWidget);
    expect(find.byKey(const Key('thread-cancel-dispute')), findsNothing);
  });

  testWidgets('an own report can be withdrawn', (t) async {
    await openOrder(t, working('p1', open: true), dispute: report('consumer'));
    expect(find.text('Вы открыли спор. Заказ в работе, решение примет поддержка.'), findsOneWidget);
    await tapKey(t, 'history-dispute-open');
    expect(find.byKey(const Key('thread-cancel-dispute')), findsOneWidget);
  });

  testWidgets('a rejected report leaves the order in work and offers a new one', (t) async {
    await openOrder(t, working('p1', status: 'rejected'), dispute: report('consumer', status: DisputeStatus.rejected, resolution: 'Оснований нет.'));
    expect(find.text('Заказ остаётся в работе'), findsOneWidget);
    expect(find.text('Решение поддержки: Оснований нет.'), findsOneWidget);
    expect(find.text('Открыть новый спор'), findsOneWidget);
  });

  testWidgets('a refused amount makes the dispute the main call', (t) async {
    await openOrder(t, working('p1', more: ['estimate_proposed', 'estimate_rejected']));
    expect(find.descendant(of: find.byKey(const Key('history-dispute')), matching: find.text('Открыть спор')), findsOneWidget);
    expect(find.text('Не согласны с суммой или работой'), findsNothing);
  });

  testWidgets('a completion by decision is named as such', (t) async {
    final order = working('p1', status: 'resolved', control: {'complete'}, more: ['complete'])
      ..status = BookingStatus.completed
      ..finalPrice = 9500;
    await openOrder(t, order, dispute: report('consumer', status: DisputeStatus.resolved, resolution: 'Сумма верна.'));
    expect(find.text('Спор решён: заказ завершён'), findsOneWidget);
    expect(find.text('Сумма по решению'), findsOneWidget);
  });

  testWidgets('the notification of a company dispute says so and opens the order', (t) async {
    final center = NotificationCenter(
      remote: FakeNotifications([
        AppNotification(id: 3, bookingId: 'p1', serviceTitle: 'Электрик', status: BookingStatus.inProgress, at: DateTime(2026, 12, 7, 10), read: false, action: 'dispute_opened', orderNumber: 'Z-100042'),
      ]),
    );
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, notifications: center, orders: FakeOrdersApi([working('p1')]));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-notifications')));
    await t.pumpAndSettle();
    expect(find.text('Открыт спор'), findsOneWidget);
    expect(find.textContaining('Компания открыла спор по заказу №Z-100042'), findsOneWidget);
    await tapKey(t, 'notification-3');
    expect(find.byKey(const Key('order-history')), findsOneWidget);
  });

  test('the backend reads who opened a dispute', () async {
    final api = HttpBackend(
      baseUrl: 'https://x.test',
      send: (_) async => http.Response(
        jsonEncode([
          {'id': 'd1', 'reason': 'price', 'description': 'x', 'status': 'open', 'openedBy': 'business'},
        ]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    expect((await api.disputes('b1')).single.byBusiness, isTrue);
  });
}
