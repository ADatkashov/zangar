// The order lists on narrow phones with 200% system text: nothing overflows and no line of a card is lost.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show start;
import 'booking_test.dart' show pause;
import 'orders_fakes.dart';
import 'orders_test.dart' show openOrders, reveal, tapKey;

const _title = 'Замена смесителя и подводки на кухне с выездом';
const _reason = 'Изменились планы, мастер понадобится только в следующем месяце';

/// Scrolls to the card and checks that [line] is inside the widget keyed [key].
Future<void> _shows(WidgetTester t, String key, String line) async {
  await reveal(t, key);
  expect(find.descendant(of: find.byKey(Key(key)), matching: find.textContaining(line)), findsOneWidget);
  expect(t.takeException(), isNull);
}

void main() {
  for (final width in [320.0, 360.0]) {
    testWidgets('home service cards at $width dp and text 200%', (t) async {
      await openOrders(t, [
        FakeOrder('a1', title: _title, status: BookingStatus.enRoute, master: 'Ерлан Сейтов-Ахметжанов'),
        completedOrder('c1', price: 1250000),
        completedOrder('c2', reviewed: true),
        FakeOrder('x1', title: _title, status: BookingStatus.cancelled, cancelReason: _reason),
        FakeOrder('x2', status: BookingStatus.declined, autoDeclined: true),
      ], size: Size(width, 800), textScale: 2);
      await _shows(t, 'order-card-a1', 'Ерлан Сейтов-Ахметжанов · ');
      await tapKey(t, 'orders-tab-completed');
      await _shows(t, 'order-card-c1', 'Ерлан С.');
      await reveal(t, 'order-rate-c1');
      await _shows(t, 'order-card-c2', 'Отзыв на проверке');
      await tapKey(t, 'orders-tab-cancelled');
      await _shows(t, 'order-card-x1', _reason);
      expect(find.byKey(const Key('order-cancel-reason')), findsOneWidget);
      await _shows(t, 'order-card-x2', 'автоматически отклонён');
      expect(find.byKey(const Key('order-auto-declined')), findsOneWidget);
    });

    testWidgets('salon visit card at $width dp and text 200%', (t) async {
      await start(t, FakeBeauty()..appointments = [appointment(status: 'pending')], size: Size(width, 800), textScale: 2);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await _shows(t, 'beauty-order-a1', 'Красота');
    });
  }
}
