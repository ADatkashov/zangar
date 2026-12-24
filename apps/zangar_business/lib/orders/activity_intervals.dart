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

/// One vertical slice of the ref-53 day axis, in minutes of the day. A slice either
/// holds overlapping bookings ([orders]), is bookable free time ([free]) or is blank.
typedef DaySegment = ({int from, int to, List<Order> orders, bool free});

/// Splits the day into contiguous slices. Free slices (15 minutes and more) exist only
/// inside the working [window] and only when every booking has a known duration:
/// an unknown one could cover any of the gaps. Without a window the axis spans the
/// bookings alone.
List<DaySegment> daySegments(List<Order> orders, (int, int)? window) {
  int startOf(Order o) => o.slot.hour * 60 + o.slot.minute;
  int endOf(Order o) {
    final end = startOf(o) + (o.slotMinutes ?? 0);
    return end > 24 * 60 ? 24 * 60 : end;
  }

  final sorted = [...orders]..sort((a, b) => startOf(a).compareTo(startOf(b)));
  if (window == null && sorted.isEmpty) return const [];
  final clusters = <({int from, int to, List<Order> orders})>[];
  for (final order in sorted) {
    final from = startOf(order);
    final to = endOf(order);
    if (clusters.isNotEmpty && (from < clusters.last.to || from == clusters.last.from)) {
      final last = clusters.removeLast();
      clusters.add((from: last.from, to: to > last.to ? to : last.to, orders: [...last.orders, order]));
    } else {
      clusters.add((from: from, to: to, orders: [order]));
    }
  }
  var first = window?.$1 ?? clusters.first.from;
  var last = window?.$2 ?? clusters.first.to;
  for (final cluster in clusters) {
    if (cluster.from < first) first = cluster.from;
    if (cluster.to > last) last = cluster.to;
  }
  first = first ~/ 60 * 60;
  last = (last + 59) ~/ 60 * 60;
  final known = orders.every((o) => (o.slotMinutes ?? 0) > 0);
  final result = <DaySegment>[];
  void gap(int from, int to) {
    if (to <= from) return;
    final cuts = [from, if (window != null) ...[window.$1, window.$2].where((c) => c > from && c < to), to];
    for (var i = 0; i + 1 < cuts.length; i++) {
      final a = cuts[i];
      final b = cuts[i + 1];
      final inside = window != null && a >= window.$1 && b <= window.$2;
      result.add((from: a, to: b, orders: const [], free: known && inside && b - a >= 15));
    }
  }

  var cursor = first;
  for (final cluster in clusters) {
    gap(cursor, cluster.from);
    result.add((from: cluster.from, to: cluster.to, orders: cluster.orders, free: false));
    cursor = cluster.to;
  }
  gap(cursor, last);
  return result;
}
