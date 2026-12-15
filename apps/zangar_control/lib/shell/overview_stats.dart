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

DateTime _dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

/// Counts for the current dashboard window ([days] long, ending today shifted
/// [agoDays] back — yesterday is days=1, agoDays=1; today is days=1, agoDays=0) and
/// the equal-length window right before it, for the honest period-over-period delta.
/// Windows are whole Almaty-local days: [start, end) by createdAt.
({int current, int previous}) periodCounts(List<ControlOrder> orders, int days, int agoDays, DateTime now) {
  final end = _dayStart(now).subtract(Duration(days: agoDays)).add(const Duration(days: 1));
  final start = end.subtract(Duration(days: days));
  final prevStart = start.subtract(Duration(days: days));
  var current = 0, previous = 0;
  for (final o in orders) {
    if (!o.createdAt.isBefore(start) && o.createdAt.isBefore(end)) {
      current++;
    } else if (!o.createdAt.isBefore(prevStart) && o.createdAt.isBefore(start)) {
      previous++;
    }
  }
  return (current: current, previous: previous);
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
