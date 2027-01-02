import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

/// Shorter gaps are not offered.
const _shortest = Duration(minutes: 30);

typedef Span = ({DateTime from, DateTime to});

DateTime _at(DateTime day, String hhmm) => DateUtils.dateOnly(day)
    .add(Duration(hours: int.parse(hhmm.substring(0, 2)), minutes: int.parse(hhmm.substring(3, 5))));

/// The hours of one specialist on [day] with nothing in them: own hours (else the salon's), minus breaks, absences and
/// bookings, from [now] on. Empty on a day off.
List<Span> freeWindows({
  required DateTime day,
  required DateTime now,
  required List<WorkingDay> salonHours,
  required SpecialistSchedule own,
  required List<Appointment> visits,
  required List<TimeOff> away,
}) {
  final week = own.days.isEmpty ? salonHours : own.days;
  final hours = week.where((h) => h.weekday == day.weekday).firstOrNull;
  if (hours == null) return const [];
  final busy = <Span>[
    for (final b in own.breaks)
      if (b.weekday == day.weekday) (from: _at(day, b.start), to: _at(day, b.end)),
    for (final v in visits) (from: v.start, to: v.end),
    for (final off in away) (from: off.from, to: off.to),
  ]..sort((a, b) => a.from.compareTo(b.from));
  final end = _at(day, hours.end);
  var free = _at(day, hours.start);
  if (now.isAfter(free)) {
    // The next full half hour.
    final late = now.difference(DateUtils.dateOnly(day)).inMinutes;
    free = DateUtils.dateOnly(day).add(Duration(minutes: (late + 29) ~/ 30 * 30));
  }
  final found = <Span>[];
  for (final span in [...busy, (from: end, to: end)]) {
    final until = span.from.isBefore(end) ? span.from : end;
    if (until.difference(free) >= _shortest) found.add((from: free, to: until));
    if (span.to.isAfter(free)) free = span.to;
  }
  return found;
}

/// Whether the specialist of [visit] is provably free for it: inside own hours (else the salon's), with no break,
/// absence or other booking (with its buffer) over it.
bool isFreeFor(
    {required Appointment visit,
    required List<WorkingDay> salonHours,
    required SpecialistSchedule own,
    required Iterable<Appointment> visits,
    required List<TimeOff> away}) {
  final day = visit.start;
  final week = own.days.isEmpty ? salonHours : own.days;
  final hours = week.where((h) => h.weekday == day.weekday).firstOrNull;
  if (hours == null) return false;
  DateTime until(Appointment a) => a.end.add(Duration(minutes: a.items.fold(0, (n, i) => n + i.buffer)));
  final from = visit.start, to = until(visit);
  if (from.isBefore(_at(day, hours.start)) || visit.end.isAfter(_at(day, hours.end))) return false;
  bool over(DateTime a, DateTime b) => a.isBefore(to) && b.isAfter(from);
  return !own.breaks.any((b) => b.weekday == day.weekday && over(_at(day, b.start), _at(day, b.end))) &&
      !away.any((off) => over(off.from, off.to)) &&
      !visits.any((a) =>
          a.id != visit.id &&
          a.specialistId == visit.specialistId &&
          a.status != 'cancelled' &&
          a.status != 'declined' &&
          over(a.start, until(a)));
}
