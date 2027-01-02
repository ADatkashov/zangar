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

enum Bucket { day, week, month }

/// Bookings and confirmed money of one specialist or service.
class Total {
  Total(this.name);
  final String name;
  int bookings = 0;
  int paid = 0;
}

/// Totals of the appointments whose visit date is in the range. Money is only what the salon confirmed
/// (`succeeded`, where the confirmed amount always equals the price less any promo discount) or still has to check.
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
      final master = id == null ? null : masters.putIfAbsent(id, () => Total(a.specialistName ?? ''));
      final service = services.putIfAbsent(a.fullTitle, () => Total(a.fullTitle));
      if (a.status != 'cancelled' && a.status != 'declined') {
        master?.bookings++;
        service.bookings++;
      }
      if (a.status == 'completed') completed++;
      if (const {'processing', 'succeeded', 'disputed'}.contains(a.paymentStatus)) payments.add(a);
      if (a.paymentStatus == 'processing') toCheck += a.payable;
      if (a.paymentStatus != 'succeeded') continue;
      paid += a.payable;
      paidCount++;
      master?.paid += a.payable;
      service.paid += a.payable;
      final method = a.paymentMethod;
      if (method != null) byMethod[method] = (byMethod[method] ?? 0) + a.payable;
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
  final masters = <String, Total>{};
  final services = <String, Total>{};
  int completed = 0;

  Bucket get bucketSize {
    final days = range.duration.inDays;
    return days < 8 ? Bucket.day : (days > 62 ? Bucket.month : Bucket.week);
  }

  int get average => paidCount == 0 ? 0 : (paid / paidCount).round();
  int percent(int part) => total == 0 ? 0 : (part * 100 / total).round();

  /// Confirmed money by day, week or month of the range.
  List<(DateTime, DateTime, int)> buckets() {
    final size = bucketSize;
    final result = <(DateTime, DateTime, int)>[];
    var from = range.start;
    while (!from.isAfter(range.end)) {
      final next = size == Bucket.month
          ? DateTime(from.year, from.month + 1)
          : DateUtils.addDaysToDate(from, size == Bucket.day ? 1 : 7);
      var to = DateUtils.addDaysToDate(next, -1);
      if (to.isAfter(range.end)) to = range.end;
      var sum = 0;
      for (final a in payments) {
        final date = DateUtils.dateOnly(a.start);
        if (a.paymentStatus == 'succeeded' && !date.isBefore(from) && !date.isAfter(to)) sum += a.payable;
      }
      result.add((from, to, sum));
      from = next;
    }
    return result;
  }
}
