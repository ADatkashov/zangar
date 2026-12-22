import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;

const _sp = Specialist(id: 'sp', name: 'Ерлан', active: true, linked: true);

Order _o(String id, int day, int hour, int minutes) => Order(
  id: id,
  slot: DateTime(2026, 12, day, hour),
  slotMinutes: minutes,
  specialistId: 'sp',
  status: OrderStatus.assigned,
  serviceTitle: 'Услуга $id',
  street: 'ул. Абая',
  apartment: '',
  version: 1,
);

void main() {
  testWidgets('week grid places each booking in its day column and scales height by duration', (t) async {
    final api = FakeApi([_o('a', 16, 9, 120), _o('b', 17, 15, 60)]);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EmployeeActivityScreen(api: api, specialist: _sp, initialMonth: DateTime(2026, 12, 16)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-week-grid')), findsOneWidget);
    final a = t.getRect(find.byKey(const Key('week-grid-order-a')));
    final b = t.getRect(find.byKey(const Key('week-grid-order-b')));
    expect(a.height, closeTo(2 * b.height + 2, 2), reason: 'a 2 h booking is twice as tall as a 1 h one');
    expect(a.left, lessThan(b.left), reason: 'Wednesday column is left of Thursday');
    expect(b.top, greaterThan(a.top));
  });
}
