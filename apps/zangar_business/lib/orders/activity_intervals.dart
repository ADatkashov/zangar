import 'models.dart';

/// The specialist's bookings grouped by calendar day.
Map<DateTime, List<Order>> activityByDay(List<Order> orders, String specialistId) {
  final result = <DateTime, List<Order>>{};
  for (final order in orders) {
    if (order.specialistId != specialistId) continue;
    final slot = order.slot;
    final day = DateTime(slot.year, slot.month, slot.day);
    result.putIfAbsent(day, () => []).add(order);
  }
  return result;
}
