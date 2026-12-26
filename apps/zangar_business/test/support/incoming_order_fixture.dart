import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/incoming_order_screen.dart';
import 'package:zangar_business/ui/notifications_screen.dart';
import 'package:zangar_design/zangar_design.dart';

IncomingOrderScreen incomingOrderFixture(OrdersApi api) {
  final rich = Order(
    id: 'o17',
    status: OrderStatus.pending,
    serviceTitle: 'Замена смесителя',
    slot: CityTime.now().copyWith(
      hour: 15,
      minute: 0,
      second: 0,
      millisecond: 0,
      microsecond: 0,
    ),
    slotMinutes: 120,
    street: 'Алматы, ул. Абая, 150',
    apartment: '32',
    note: 'Старый смеситель течёт, нужно заменить на новый.',
    version: 1,
    serviceId: 's1',
    orderNumber: 'HS-45829',
    priceType: 'fixed',
    priceFrom: 18000,
    currency: 'KZT',
    decisionDeadline: CityTime.now().add(
      const Duration(minutes: 2, seconds: 57),
    ),
    customerName: 'Ануар М.',
  );
  return IncomingOrderScreen(
    api: api,
    order: rich,
    notificationsBuilder: (_) => NotificationsScreen(api: api),
  );
}
