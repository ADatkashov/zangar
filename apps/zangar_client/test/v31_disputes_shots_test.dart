// Opt-in V3.1 captures of the dispute form and thread (see support/shot.dart); skipped in the normal run.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/disputes/threads_api.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support/shot.dart';
import 'threads_test.dart' show FakeThreadsApi;

void main() {
  testWidgets('dispute captures', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    final threads = FakeThreadsApi()
      ..seed(const DisputeThreadRef('f2', 'd1'), [ThreadMessage(id: 'm1', authorRole: 'control', body: 'Приняли обращение, связываемся с мастером.', photos: const [], createdAt: DateTime(2026, 12, 12, 16, 20))]);
    final backend = FakeBackend(services: [electrician])..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Из-под смесителя всё ещё капает.', status: DisputeStatus.open));
    await signedIn(t, backend, openServices: false, size: shotLogical, threads: threads, orders: FakeOrdersApi([completedOrder('f1'), completedOrder('f2')..disputeOpen = true]), wrap: (app) => RepaintBoundary(key: key, child: app));
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'order-card-f1');
    await tapKey(t, 'history-dispute');
    await shotOf(t, key, 'dispute-form');
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await tapKey(t, 'order-card-f2');
    await shotOf(t, key, 'hub-dispute');
    await tapKey(t, 'history-dispute-open');
    await shotOf(t, key, 'dispute-thread');
    await tapKey(t, 'thread-add-message');
    await shotOf(t, key, 'dispute-composer');
  });
}
