import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

enum CalendarView { day, week, month }

/// The status chips of the bookings list.
enum BookingGroup {
  all({}),
  fresh({'pending'}),
  active({'confirmed', 'assigned', 'accepted', 'in_progress'}),
  closed({'completed', 'no_show', 'cancelled', 'declined'});

  const BookingGroup(this.statuses);
  final Set<String> statuses;
}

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

/// The first name as the V3.1 frames write specialists; the whole name when two of [all] share it.
String shortName(String name, Iterable<String> all) {
  final first = name.split(' ').first;
  return all.where((n) => n.split(' ').first == first).length > 1 ? name : first;
}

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

/// Open bookings first (soonest first), then the closed ones (newest first).
List<Appointment> searchBookings(List<Appointment> all, String query, BookingGroup group, BookingFilter filter) {
  final q = query.trim().toLowerCase();
  final found = [
    for (final a in all)
      if ((group == BookingGroup.all || group.statuses.contains(a.status)) &&
          filter.matches(a) &&
          (q.isEmpty ||
              [a.number, a.fullTitle, a.specialistName ?? '', a.clientName ?? ''].any((t) => t.toLowerCase().contains(q))))
        a
  ];
  int closed(Appointment a) => Appointment.closed.contains(a.status) ? 1 : 0;
  return found
    ..sort((a, b) {
      if (closed(a) != closed(b)) return closed(a) - closed(b);
      return closed(a) == 0 ? a.start.compareTo(b.start) : b.start.compareTo(a.start);
    });
}
