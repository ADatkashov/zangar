import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/activity_day.dart';
import 'package:zangar_business/ui/v31_work_theme.dart';
import 'package:zangar_design/zangar_design.dart';

Order _o(String id, int hour, int? minutes, {int minute = 0, OrderStatus status = OrderStatus.assigned}) => Order(
  id: id,
  slot: DateTime(2026, 12, 16, hour, minute),
  slotMinutes: minutes,
  status: status,
  serviceTitle: 'Установка смесителя $id',
  street: 'ул. Абая, 123',
  apartment: '45',
  version: 1,
);

Future<void> _pump(WidgetTester t, List<Order> orders, {double width = 400, double scale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 2400);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: businessTheme(Brightness.light),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
      home: Scaffold(
        body: SingleChildScrollView(child: ActivityDay(orders: orders, onOpen: (_) {})),
      ),
    ),
  );
}

void main() {
  testWidgets('bookings are V3 timeline items marked by their state', (t) async {
    await _pump(t, [
      _o('a', 9, 90, status: OrderStatus.completed),
      _o('b', 14, 60, status: OrderStatus.inProgress),
      _o('c', 17, 60),
    ]);
    final items = t.widgetList<ZV31TimelineItem>(find.byType(ZV31TimelineItem)).toList();
    expect([for (final i in items) i.state], [ZV31StepState.done, ZV31StepState.current, ZV31StepState.next]);
    expect([for (final i in items) i.time], ['09:00–10:30', '14:00–15:00', '17:00–18:00']);
    expect(t.getSize(find.byKey(const Key('activity-order-a'))).height, greaterThanOrEqualTo(48));
  });

  testWidgets('a day without bookings says so', (t) async {
    await _pump(t, const []);
    expect(find.byKey(const Key('activity-empty-day')), findsOneWidget);
  });

  testWidgets('no overflow at 320dp with 200% text', (t) async {
    await _pump(t, [_o('a', 9, 15), _o('b', 9, 15, minute: 15), _o('c', 15, null)], width: 320, scale: 2);
    expect(find.text('09:00–09:15'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
