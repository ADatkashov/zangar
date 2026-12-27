import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';

import 'service_fixtures.dart' show FakeServices;
import 'order_fixtures.dart' show FakeApi;

FakeApi captureOrdersApi() {
  final a = FakeApi(
    [
      Order(
        id: 'o1',
        status: OrderStatus.pending,
        serviceTitle: 'Замена смесителя',
        slot: DateTime(2026, 12, 14, 18),
        street: 'пр. Аль-Фараби, 77/8',
        apartment: '12',
        version: 1,
      ),
      Order(
        id: 'o2',
        status: OrderStatus.confirmed,
        serviceTitle: 'Установка розетки',
        slot: DateTime(2026, 12, 15, 10),
        street: 'ул. Достык, 5',
        apartment: '3',
        note: 'Второй подъезд',
        version: 1,
      ),
      Order(
        id: 'o3',
        status: OrderStatus.assigned,
        serviceTitle: 'Прочистка засора',
        slot: DateTime(2026, 12, 16, 14),
        street: 'ул. Сатпаева, 20',
        apartment: '7',
        specialistId: 'sp1',
        specialistName: 'Ерлан',
        version: 2,
      ),
    ],
    team: const [
      Specialist(
        id: 'sp1',
        name: 'Ерлан Нурланов',
        linked: true,
        active: true,
        phone: '+7 700 123 45 67',
        specialtyRu: 'Сантехник',
        experienceYears: 7,
      ),
      Specialist(id: 'sp2', name: 'Айдар Серик', linked: true, active: true, specialtyRu: 'Электрик', experienceYears: 4),
    ],
  );
  return a;
}

FakeServices captureServicesApi() => FakeServices([
  const OfferService(
    id: 's1',
    title: 'Замена смесителя',
    summary: 'Замена с материалами',
    priceFrom: 8000,
    masterName: 'Ерлан',
    included: ['Демонтаж'],
    workStart: '09:00',
    workEnd: '18:00',
    slotMinutes: 60,
    active: true,
    categoryId: 'c1',
  ),
  const OfferService(
    id: 's2',
    title: 'Установка розетки',
    summary: 'Скрытая проводка',
    priceFrom: 3500,
    masterName: 'Айдар',
    included: [],
    workStart: '09:00',
    workEnd: '18:00',
    slotMinutes: 60,
    active: false,
    categoryId: 'c1',
  ),
]);

/// Opt-in design captures (see test/support/shot.dart); no-ops without env vars.
