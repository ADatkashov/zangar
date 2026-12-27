import 'package:zangar_business/orders/models.dart';

Order namedOrder(
  OrderStatus status,
  String id,
  String title, {
  String? specialistId,
  String number = '',
  String? priceType,
  int? priceFrom,
  String? cancelledBy,
  DateTime? decisionDeadline,
  String? cancelReasonCategory,
  String? customerName,
}) => Order(
  id: id,
  status: status,
  serviceTitle: title,
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  version: 1,
  specialistId: specialistId,
  specialistName: specialistId == null ? null : 'Ерлан',
  serviceId: 'svc1',
  orderNumber: number,
  priceType: priceType,
  priceFrom: priceFrom,
  currency: priceFrom == null ? null : 'KZT',
  cancelledBy: cancelledBy,
  decisionDeadline: decisionDeadline,
  cancelReasonCategory: cancelReasonCategory,
  customerName: customerName,
);
