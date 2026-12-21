import '../orders/orders_api.dart';

/// Pure aggregations for the Control dashboard over the already-fetched control
/// order list (server cap applies: counts are lower bounds when the list is full).
/// Kept free of widgets and of `DateTime.now()` so tests stay deterministic.

const _terminal = {'completed', 'declined', 'cancelled'};

/// Orders created within the last [days] days before [now] (inclusive of now's day).
List<ControlOrder> ordersInPeriod(
  List<ControlOrder> orders,
  int days,
  DateTime now,
) {
  final start = DateTime(
    now.year,
    now.month,
    now.day,
  ).subtract(Duration(days: days - 1));
  return [
    for (final o in orders)
      if (!o.createdAt.isBefore(start) && !o.createdAt.isAfter(now)) o,
  ];
}

/// Counts for the current dashboard window ([days] long, ending today shifted
/// [agoDays] back — yesterday is days=1, agoDays=1; today is days=1, agoDays=0) and
/// the equal-length window right before it, for the honest period-over-period delta.
/// Windows are whole Almaty-local days: [start, end) by createdAt.
({int current, int previous}) periodCounts(
  List<ControlOrder> orders,
  int days,
  int agoDays,
  DateTime now,
) {
  final range = dashboardDates(now, days, agoDays);
  final end = DateTime(range.end.year, range.end.month, range.end.day + 1);
  final start = range.start;
  final prevStart = DateTime(start.year, start.month, start.day - days);
  var current = 0, previous = 0;
  for (final o in orders) {
    if (!o.createdAt.isBefore(start) && o.createdAt.isBefore(end)) {
      current++;
    } else if (!o.createdAt.isBefore(prevStart) &&
        o.createdAt.isBefore(start)) {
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
      : orders
            .map(
              (o) => DateTime(
                o.createdAt.year,
                o.createdAt.month,
                o.createdAt.day,
              ),
            )
            .reduce((a, b) => a.isAfter(b) ? a : b);
  final buckets = List<int>.filled(days, 0);
  for (final o in orders) {
    final day = DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day);
    final index = days - 1 - lastDay.difference(day).inDays;
    if (index >= 0 && index < days) buckets[index] += 1;
  }
  return buckets;
}

/// Non-terminal orders whose slot already passed: they need operator attention.
List<ControlOrder> problemOrders(List<ControlOrder> orders, DateTime now) => [
  for (final o in orders)
    if (!_terminal.contains(o.status) && o.slot.isBefore(now)) o,
];

/// Most recent orders first (by creation, then slot).
List<ControlOrder> latestOrders(List<ControlOrder> orders, int limit) {
  final sorted = [...orders]
    ..sort((a, b) {
      final byCreated = b.createdAt.compareTo(a.createdAt);
      return byCreated != 0 ? byCreated : b.slot.compareTo(a.slot);
    });
  return sorted.take(limit).toList();
}

/// Order timestamps are parsed as Almaty wall time by HttpDisputesApi.wall.
/// Kazakhstan has used UTC+05:00 since March 2024.
DateTime almatyWallNow(DateTime instant) {
  final wall = instant.toUtc().add(const Duration(hours: 5));
  return DateTime(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  );
}

({DateTime start, DateTime end}) dashboardDates(
  DateTime now,
  int days,
  int ago,
) {
  final end = DateTime(now.year, now.month, now.day - ago);
  return (start: DateTime(end.year, end.month, end.day - days + 1), end: end);
}

/// Hourly for one day, otherwise one bucket per calendar day including idle days.
({List<int> buckets, List<ControlOrder> orders}) dashboardSeries(
  List<ControlOrder> orders,
  int days,
  int ago,
  DateTime now,
) {
  final range = dashboardDates(now, days, ago);
  final start = DateTime.utc(
    range.start.year,
    range.start.month,
    range.start.day,
  );
  final buckets = List<int>.filled(days == 1 ? 24 : days, 0);
  final selected = <ControlOrder>[];
  for (final order in orders) {
    final at = order.createdAt;
    final index = DateTime.utc(
      at.year,
      at.month,
      at.day,
    ).difference(start).inDays;
    if (index < 0 || index >= days) continue;
    buckets[days == 1 ? at.hour : index]++;
    selected.add(order);
  }
  return (buckets: buckets, orders: selected);
}

typedef DashboardPeriod = ({
  int current,
  int previous,
  List<int> buckets,
  Map<String, int> statuses,
});

DashboardPeriod summarizeBuckets(
  List<DashboardBucket> rows,
  int days,
  int ago,
) {
  final buckets = List<int>.filled(days == 1 ? 24 : days, 0);
  final statuses = <String, int>{};
  int current = 0, previous = 0;
  for (final row in rows) {
    final age = row.daysAgo - ago;
    if (age < 0 || age >= 2 * days) continue;
    if (age >= days) {
      previous += row.orders;
      continue;
    }
    current += row.orders;
    buckets[days == 1 ? row.hour : days - 1 - age] += row.orders;
    statuses[row.status] = (statuses[row.status] ?? 0) + row.orders;
  }
  return (
    current: current,
    previous: previous,
    buckets: buckets,
    statuses: statuses,
  );
}
