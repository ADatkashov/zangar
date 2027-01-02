// Opt-in V3.1 captures of the A1 dispute states (see support/shot.dart); skipped in the normal run.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/disputes/threads_api.dart';
import 'package:zangar_client/orders/orders_models.dart' show EstimateLineData;

import 'a1_dispute_test.dart' show report, working;
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show reveal, tapKey;
import 'support/shot.dart';
import 'threads_test.dart' show FakeThreadsApi;

void main() {
  const lines = [
    EstimateLineData(id: 'l1', title: 'Замена смесителя', amount: 8000, status: 'proposed', note: null, extra: false),
    EstimateLineData(id: 'l2', title: 'Замена подводки', amount: 1500, status: 'proposed', note: null, extra: true),
  ];

  /// [name] → the order, its report and the taps that follow opening it.
  Map<String, (FakeOrder, Dispute?, List<String>)> states() => {
        'waiting': (working('p1', more: ['estimate_proposed'])..estimateLines = lines, null, const []),
        'refused': (working('p1', more: ['estimate_proposed', 'estimate_rejected']), null, const []),
        'form': (working('p1'), null, const ['history-dispute']),
        'open-mine': (working('p1', open: true), report('consumer'), const []),
        'thread-mine': (working('p1', open: true), report('consumer'), const ['history-dispute-open']),
        'open-partner': (working('p1', open: true), report('business'), const []),
        'thread-partner': (working('p1', open: true), report('business'), const ['history-dispute-open']),
        'done': (
          working('p1', status: 'resolved', control: {'complete'}, more: ['complete'])
            ..status = BookingStatus.completed
            ..finalPrice = 9500,
          report('consumer', status: DisputeStatus.resolved, resolution: 'сумма соответствует выполненным работам.'),
          const [],
        ),
        'cancelled': (
          working('p1', status: 'resolved', control: {'cancel'}, more: ['cancel'])..status = BookingStatus.cancelled,
          report('consumer', status: DisputeStatus.resolved, resolution: 'работы не выполнены.'),
          const [],
        ),
        'rejected': (working('p1', status: 'rejected'), report('consumer', status: DisputeStatus.rejected, resolution: 'оснований для изменения не найдено.'), const []),
      };

  for (final name in states().keys) {
    testWidgets('a1 capture $name', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      phoneChrome(t);
      final key = GlobalKey();
      final (order, dispute, taps) = states()[name]!;
      final threads = FakeThreadsApi()
        ..seed(const DisputeThreadRef('p1', 'd1'), [ThreadMessage(id: 'm1', authorRole: 'control', body: 'Приняли обращение, проверяем смету и переписку.', photos: const [], createdAt: DateTime(2026, 12, 30, 16, 20))]);
      final backend = FakeBackend(services: [electrician]);
      if (dispute != null) backend.disputeList.add(dispute);
      await signedIn(t, backend, openServices: false, size: shotLogical, threads: threads, orders: FakeOrdersApi([order]), wrap: (app) => RepaintBoundary(key: key, child: app));
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      if (order.status != BookingStatus.inProgress) await tapKey(t, 'orders-tab-${order.status.name}');
      await tapKey(t, 'order-card-p1');
      for (final k in taps) {
        await tapKey(t, k);
      }
      if (name == 'form') {
        await t.enterText(find.byKey(const Key('fb-description')), 'Итоговая сумма выше, чем мы договаривались');
        FocusManager.instance.primaryFocus?.unfocus();
      }
      await shotOf(t, key, 'a1-$name');
      if (name == 'waiting' || name == 'refused') {
        await reveal(t, 'history-help');
        await shotOf(t, key, 'a1-$name-end');
      }
    });
  }
}
