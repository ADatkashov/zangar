import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';

import 'support/shot.dart';
import 'order_fixtures.dart' show FakeApi;

const employee = Specialist(
  id: 'sp', name: 'Ерлан Ахметов', specialtyRu: 'Сантехник',
  active: true, linked: true,
);

FakeApi calendarFixture() => FakeApi([
  for (final item in [
    (9,120,'Установка смесителя','ул. Абая, 123','45'),
    (12,120,'Ремонт унитаза','ул. Сатпаева, 56',''),
    (15,150,'Замена труб','ул. Достык, 78','12'),
  ])
    Order(id: '${item.$1}',slot: DateTime(2026,12,16,item.$1),slotMinutes:item.$2,
      specialistId: employee.id, status: OrderStatus.assigned, serviceTitle: item.$3,
      street:item.$4, apartment:item.$5, version:1),
])..days=[for(int i=1;i<=6;i++) WorkDay(weekday:i,start:'09:00',end:'19:00')];

void main(){
  testWidgets('calendar 53 capture',skip:!shotsEnabled,(t)async{
    await captureScreen(t,'calendar',EmployeeActivityScreen(api:calendarFixture(),specialist:employee,initialMonth:DateTime(2026,12,16)),settle:(t)async{
      await t.pumpAndSettle();
      // W4: week is the default mode now; this legacy capture shows month mode.
      await t.tap(find.byKey(const Key('activity-mode-month')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('activity-day-2026-12-16')));
      await t.pumpAndSettle();
    });
  });
}
