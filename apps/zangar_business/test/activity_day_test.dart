import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/activity_intervals.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/activity_day.dart';
import 'package:zangar_design/zangar_design.dart';

Order _o(String id, int hour, int? minutes, {int minute = 0}) => Order(
  id: id,
  slot: DateTime(2026, 12, 16, hour, minute),
  slotMinutes: minutes,
  status: OrderStatus.assigned,
  serviceTitle: 'Установка смесителя $id',
  street: 'ул. Абая, 123',
  apartment: '45',
  version: 1,
);

const _window = WorkDay(weekday: 3, start: '09:00', end: '19:00');

Future<void> _pump(WidgetTester t, List<Order> orders, {WorkDay? window = _window, double width = 400, double scale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 2400);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ActivityDay(title: 'День', window: window, orders: orders, onOpen: (_) {}),
        ),
      ),
    ),
  );
}

String _value(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key('$key-value'))).data!;

void main() {
  test('day segments: overlaps cluster, short gaps and time outside the window are not free', () {
    final segments = daySegments([_o('a', 8, 120), _o('b', 9, 30), _o('c', 10, 60, minute: 10)], (540, 720));
    expect([for (final s in segments) (s.from, s.to, s.orders.length, s.free)], [
      (480, 600, 2, false),
      (600, 610, 0, false),
      (610, 670, 1, false),
      (670, 720, 0, true),
    ]);
  });

  testWidgets('booked and free slots sit on the time axis in order', (t) async {
    await _pump(t, [_o('a', 9, 120), _o('b', 12, 120), _o('c', 15, 150)]);
    final a = t.getRect(find.byKey(const Key('activity-order-a')));
    final free = t.getRect(find.byKey(const Key('activity-free-660')));
    final b = t.getRect(find.byKey(const Key('activity-order-b')));
    expect(free.top, greaterThan(a.bottom));
    expect(b.top, greaterThan(free.bottom));
    expect(t.getRect(find.text('12:00')).center.dy, closeTo(b.top, 8));
    expect(find.text('Свободно (1 ч 30 мин)'), findsOneWidget);
    expect(_value(t, 'activity-summary-free'), '3 ч 30 мин');
    expect(_value(t, 'activity-summary-load'), '65%');
  });

  testWidgets('an unknown duration offers no free slot and no load figure', (t) async {
    await _pump(t, [_o('a', 9, 60), _o('b', 12, null)]);
    expect(find.textContaining('Свободно'), findsNothing);
    expect(find.text('12:00 – 12:00'), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('activity-block-time-b'))).data, '12:00');
    expect(_value(t, 'activity-summary-free'), '—');
    expect(_value(t, 'activity-summary-load'), '—');
  });

  testWidgets('a day without working hours and bookings is empty, not free', (t) async {
    await _pump(t, const [], window: null);
    expect(find.byKey(const Key('activity-empty-day')), findsOneWidget);
    expect(_value(t, 'activity-summary-orders'), '0');
  });

  testWidgets('no overflow at 320dp with 200% text', (t) async {
    await _pump(t, [_o('a', 9, 15), _o('b', 9, 15, minute: 15), _o('c', 15, 600)], width: 320, scale: 2);
    expect(t.takeException(), isNull);
  });
}
