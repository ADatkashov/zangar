import 'models.dart';

/// Merged busy intervals [start, end) in minutes-of-day for a day, clipped to
/// the work window. Null duration when any occupying order lacks `slotMinutes`.
({List<(int, int)> busy, bool known}) busyIntervals(List<Order> orders, int start, int end) {
  final intervals = <(int, int)>[];
  var known = true;
  for (final order in orders) {
    if (order.status == OrderStatus.cancelled || order.status == OrderStatus.declined) continue;
    final duration = order.slotMinutes;
    if (duration == null || duration <= 0) {
      known = false;
      continue;
    }
    final orderStart = order.slot.hour * 60 + order.slot.minute;
    final from = orderStart < start ? start : orderStart;
    final to = orderStart + duration > end ? end : orderStart + duration;
    if (to > from) intervals.add((from, to));
  }
  intervals.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final interval in intervals) {
    if (merged.isNotEmpty && interval.$1 <= merged.last.$2) {
      final last = merged.removeLast();
      merged.add((last.$1, interval.$2 > last.$2 ? interval.$2 : last.$2));
    } else {
      merged.add(interval);
    }
  }
  return (busy: merged, known: known);
}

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
