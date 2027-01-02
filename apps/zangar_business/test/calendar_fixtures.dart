import 'package:zangar_business/orders/models.dart';

import 'order_fixtures.dart' show FakeApi;

const calendarTeam = [
  Specialist(id: 'sp1', name: 'Ерлан Садыков', linked: true, active: true, specialtyRu: 'Сантехник'),
  Specialist(id: 'sp2', name: 'Данияр Касымов', linked: true, active: true),
  Specialist(id: 'sp3', name: 'Асхат Мухтаров', linked: true, active: true),
  Specialist(id: 'sp4', name: 'Нурлан Ахметов', linked: true, active: true),
];

FakeApi calendarDayFixture(DateTime day) {
  var n = 0;
  Order order(int h, int m, String title, String street, String? sp, OrderStatus status, {int minutes = 90, int shift = 0}) {
    final person = sp == null ? null : calendarTeam.firstWhere((p) => p.id == sp);
    return Order(
      id: 'o${n++}',
      status: status,
      serviceTitle: title,
      slot: DateTime(day.year, day.month, day.day + shift, h, m),
      slotMinutes: minutes,
      street: street,
      apartment: '',
      version: 1,
      serviceId: 'svc1',
      specialistId: sp,
      specialistName: person?.name,
    );
  }

  return FakeApi([
    order(9, 0, 'Монтаж люстры', 'ул. Жандосова, 58', 'sp1', OrderStatus.completed),
    order(17, 0, 'Замена розетки', 'ул. Абая, 12', 'sp1', OrderStatus.assigned),
    order(11, 0, 'Ремонт проводки', 'ул. Сатпаева, 90', 'sp2', OrderStatus.inProgress, minutes: 240),
    order(17, 30, 'Сборка шкафа', 'ул. Достык, 5', 'sp3', OrderStatus.assigned),
    order(14, 0, 'Замена смесителя', 'ул. Гоголя, 7', null, OrderStatus.confirmed),
    order(16, 0, 'Чистка кондиционера', 'ул. Толе би, 3', null, OrderStatus.confirmed),
    order(10, 0, 'Монтаж полки', 'ул. Абая, 1', 'sp1', OrderStatus.assigned, shift: -2),
    order(12, 0, 'Ремонт крана', 'ул. Абая, 2', 'sp2', OrderStatus.assigned, shift: -1),
    order(10, 0, 'Засор', 'ул. Абая, 3', null, OrderStatus.confirmed, shift: 1),
    order(10, 0, 'Обои', 'ул. Абая, 4', 'sp2', OrderStatus.assigned, shift: 3),
  ], team: calendarTeam)
    ..days = [for (var i = 1; i <= 6; i++) WorkDay(weekday: i, start: i == 6 ? '10:00' : '09:00', end: i == 6 ? '16:00' : '19:00')]
    ..specialistScheduleData['sp1'] = [for (var i = 1; i <= 6; i++) WorkDay(weekday: i, start: i == 6 ? '10:00' : '09:00', end: i == 6 ? '16:00' : '19:00')];
}
