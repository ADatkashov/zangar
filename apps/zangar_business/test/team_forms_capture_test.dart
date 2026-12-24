import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/employee_orders_screen.dart';
import 'package:zangar_business/ui/specialist_form.dart' show SpecialistFormScreen;

import 'capture_fixtures.dart' show captureServicesApi;
import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

const _erlan = Specialist(
  id: 'sp1',
  name: 'Ерлан Ахметов',
  linked: true,
  active: true,
  phone: '+77001234567',
  specialtyRu: 'Сантехник',
  experienceYears: 7,
);

FakeApi _api() {
  Order job(String id, OrderStatus status, String number, String title, String street, DateTime slot, int price) => Order(
    id: id,
    status: status,
    serviceTitle: title,
    slot: slot,
    slotMinutes: 120,
    street: street,
    apartment: '',
    version: 1,
    specialistId: 'sp1',
    orderNumber: number,
    priceType: 'fixed',
    priceFrom: price,
    currency: 'KZT',
  );
  final api = FakeApi([
    job('j1', OrderStatus.inProgress, 'ZB-1022', 'Замена труб', 'пр. Достык, 78, кв. 12', DateTime(2026, 12, 16, 15), 35000),
    job('j2', OrderStatus.assigned, 'ZB-1023', 'Ремонт унитаза', 'ул. Сатпаева, 56', DateTime(2026, 12, 16, 12), 18000),
    job('j3', OrderStatus.enRoute, 'ZB-1021', 'Прочистка канализации', 'ул. Розыбакиева, 201', DateTime(2026, 12, 16, 10), 20000),
    job('j4', OrderStatus.completed, 'ZB-1020', 'Установка бойлера', 'ул. Толе би, 45', DateTime(2026, 12, 15, 10), 55000),
    job('j5', OrderStatus.completed, 'ZB-1019', 'Установка смесителя', 'ул. Абая, 123, кв. 45', DateTime(2026, 12, 14, 16), 25000),
  ], team: const [_erlan]);
  api.days = [for (var d = 1; d <= 6; d++) WorkDay(weekday: d, start: '09:00', end: '19:00')];
  api.specialistScheduleData['sp1'] = api.days;
  api.statsById['sp1'] = const SpecialistStats(specialistId: 'sp1', completedOrders: 24, activeOrders: 3, publishedReviews: 10, ratingAvg: 4.9);
  return api;
}

void main() {
  testWidgets('ref 48 add employee', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref48', SpecialistFormScreen(api: _api(), services: captureServicesApi()));
  });
  testWidgets('ref 50 edit employee', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref50', SpecialistFormScreen(api: _api(), services: captureServicesApi(), existing: _erlan));
  });
  testWidgets('ref 68 invite', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref68', SpecialistFormScreen(api: _api(), services: captureServicesApi(), invite: true));
  });
  testWidgets('ref 54 employee orders', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref54', EmployeeOrdersScreen(api: _api(), specialist: _erlan));
  });
}
