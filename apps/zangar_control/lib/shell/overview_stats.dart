import '../orders/orders_api.dart';

/// Pure aggregations for the Control dashboard over the already-fetched control
/// order list (server cap applies: counts are lower bounds when the list is full).
/// Kept free of widgets and of `DateTime.now()` so tests stay deterministic.

const _terminal = {'completed', 'declined', 'cancelled'};

/// Orders created within the last [days] days before [now] (inclusive of now's day).
List<ControlOrder> ordersInPeriod(List<ControlOrder> orders, int days, DateTime now) {
  final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1));
  return [for (final o in orders) if (!o.createdAt.isBefore(start) && !o.createdAt.isAfter(now)) o];
}

/// Counts per status, only for statuses present in the list.
Map<String, int> statusCounts(List<ControlOrder> orders) {
  final counts = <String, int>{};
  for (final o in orders) {
    counts[o.status] = (counts[o.status] ?? 0) + 1;
  }
  return counts;
}

/// Orders per day for the last [days] days ending at the latest order's day
/// (or [now]'s day when the list is empty) — anchored to data, not the wall clock,
/// so fixture/demo datasets still show their dynamics.
List<int> dailyCounts(List<ControlOrder> orders, int days, DateTime now) {
  final lastDay = orders.isEmpty
      ? DateTime(now.year, now.month, now.day)
      : orders.map((o) => DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day)).reduce((a, b) => a.isAfter(b) ? a : b);
  final buckets = List<int>.filled(days, 0);
  for (final o in orders) {
    final day = DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day);
    final index = days - 1 - lastDay.difference(day).inDays;
    if (index >= 0 && index < days) buckets[index] += 1;
  }
  return buckets;
}

/// Non-terminal orders whose slot already passed: they need operator attention.
List<ControlOrder> problemOrders(List<ControlOrder> orders, DateTime now) =>
    [for (final o in orders) if (!_terminal.contains(o.status) && o.slot.isBefore(now)) o];

/// Most recent orders first (by creation, then slot).
List<ControlOrder> latestOrders(List<ControlOrder> orders, int limit) {
  final sorted = [...orders]..sort((a, b) {
      final byCreated = b.createdAt.compareTo(a.createdAt);
      return byCreated != 0 ? byCreated : b.slot.compareTo(a.slot);
    });
  return sorted.take(limit).toList();
}
