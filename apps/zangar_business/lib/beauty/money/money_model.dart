import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

enum Period { today, week, month, quarter, custom }

/// The calendar period around [now]; [custom] is what the user picked.
DateTimeRange periodRange(Period period, DateTime now, [DateTimeRange? custom]) {
  final day = DateUtils.dateOnly(now);
  final monday = DateUtils.addDaysToDate(day, 1 - day.weekday);
  return switch (period) {
    Period.today => DateTimeRange(start: day, end: day),
    Period.week => DateTimeRange(start: monday, end: DateUtils.addDaysToDate(monday, 6)),
    Period.month => DateTimeRange(start: DateTime(day.year, day.month), end: DateTime(day.year, day.month + 1, 0)),
    Period.quarter => DateTimeRange(
        start: DateTime(day.year, (day.month - 1) ~/ 3 * 3 + 1), end: DateTime(day.year, (day.month - 1) ~/ 3 * 3 + 4, 0)),
    Period.custom => custom ?? DateTimeRange(start: day, end: day),
  };
}

class MasterTotal {
  MasterTotal(this.name);
  final String name;
  int bookings = 0;
  int paid = 0;
}

/// Totals of the appointments whose visit date is in the range. Money is only what the salon confirmed
/// (`succeeded`, where the confirmed amount always equals the booked price) or still has to check.
class MoneyStats {
  MoneyStats(Iterable<Appointment> all, this.range) {
    for (final a in all) {
      final date = DateUtils.dateOnly(a.start);
      if (date.isBefore(range.start) || date.isAfter(range.end)) continue;
      total++;
      if (a.status == 'cancelled') cancelled++;
      if (a.status == 'no_show') noShows++;
      if (a.status != 'cancelled' && a.status != 'declined') bookings++;
      final id = a.specialistId;
      final master = id == null ? null : masters.putIfAbsent(id, () => MasterTotal(a.specialistName ?? ''));
      if (master != null && a.status != 'cancelled' && a.status != 'declined') master.bookings++;
      if (const {'processing', 'succeeded', 'disputed'}.contains(a.paymentStatus)) payments.add(a);
      if (a.paymentStatus == 'processing') toCheck += a.price;
      if (a.paymentStatus != 'succeeded') continue;
      paid += a.price;
      paidCount++;
      master?.paid += a.price;
      final method = a.paymentMethod;
      if (method != null) byMethod[method] = (byMethod[method] ?? 0) + a.price;
    }
    payments.sort((a, b) => b.start.compareTo(a.start));
  }

  final DateTimeRange range;
  int total = 0;
  int bookings = 0;
  int cancelled = 0;
  int noShows = 0;
  int paid = 0;
  int paidCount = 0;
  int toCheck = 0;
  final payments = <Appointment>[];
  final byMethod = <String, int>{};
  final masters = <String, MasterTotal>{};

  int get average => paidCount == 0 ? 0 : (paid / paidCount).round();
  int percent(int part) => total == 0 ? 0 : (part * 100 / total).round();

  /// Confirmed money by week of the range, or by month when the range is long.
  List<(DateTime, DateTime, int)> buckets() {
    final monthly = range.duration.inDays > 62;
    final result = <(DateTime, DateTime, int)>[];
    var from = range.start;
    while (!from.isAfter(range.end)) {
      final next = monthly ? DateTime(from.year, from.month + 1) : DateUtils.addDaysToDate(from, 7);
      var to = DateUtils.addDaysToDate(next, -1);
      if (to.isAfter(range.end)) to = range.end;
      var sum = 0;
      for (final a in payments) {
        final date = DateUtils.dateOnly(a.start);
        if (a.paymentStatus == 'succeeded' && !date.isBefore(from) && !date.isAfter(to)) sum += a.price;
      }
      result.add((from, to, sum));
      from = next;
    }
    return result;
  }
}
