import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

enum CalendarView { day, week, month }

/// What the user narrowed the calendar to; empty means everything.
class BookingFilter {
  const BookingFilter({this.status, this.masters = const {}, this.serviceId});
  final String? status;
  final Set<String> masters;
  final String? serviceId;

  bool get isEmpty => status == null && masters.isEmpty && serviceId == null;

  bool matches(Appointment a) =>
      (status == null || a.status == status) &&
      (masters.isEmpty || masters.contains(a.specialistId)) &&
      (serviceId == null || a.serviceId == serviceId || a.items.any((i) => i.serviceId == serviceId));
}

/// A cancelled or declined booking takes no time; it is only drawn when the user filters for it.
bool occupies(Appointment a) => a.status != 'cancelled' && a.status != 'declined';

DateTime weekStart(DateTime d) => DateUtils.addDaysToDate(DateUtils.dateOnly(d), 1 - d.weekday);

/// The dates loaded for a view: the week around the day, or the whole weeks of the month.
DateTimeRange viewRange(CalendarView view, DateTime day) {
  if (view != CalendarView.month) {
    final from = weekStart(day);
    return DateTimeRange(start: from, end: DateUtils.addDaysToDate(from, 6));
  }
  final from = weekStart(DateTime(day.year, day.month));
  final last = DateTime(day.year, day.month + 1, 0);
  return DateTimeRange(start: from, end: DateUtils.addDaysToDate(last, 7 - last.weekday));
}

List<Appointment> onDay(Iterable<Appointment> all, DateTime day, BookingFilter filter) =>
    all.where((a) => DateUtils.isSameDay(a.start, day) && filter.matches(a)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

/// Bookings that take time on [day], for the day counters.
int busyCount(Iterable<Appointment> all, DateTime day, BookingFilter filter) =>
    onDay(all, day, filter).where(occupies).length;

/// History and search: newest first; an empty query lists what has already passed.
List<Appointment> searchBookings(List<Appointment> all, String query, DateTime now) {
  final q = query.trim().toLowerCase();
  final found = all.where((a) => q.isEmpty
      ? a.start.isBefore(now) || Appointment.closed.contains(a.status)
      : [a.number, a.fullTitle, a.specialistName ?? ''].any((t) => t.toLowerCase().contains(q)));
  return found.toList()..sort((a, b) => b.start.compareTo(a.start));
}
