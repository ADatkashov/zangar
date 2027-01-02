import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'kit.dart';

/// The specialist's working week as the server knows it: own weekly hours, or the salon's when there are none, with
/// breaks and time off.
class BeautyHours {
  BeautyHours(ProSchedule own, ProSalon? salon)
    : hours = own.days.isNotEmpty
          ? own.days
          : [for (final d in salon?.hours ?? const []) ProInterval(d.weekday, d.start, d.end)],
      breaks = own.breaks,
      timeOff = own.timeOff;

  final List<ProInterval> hours;
  final List<ProInterval> breaks;
  final List<ProTimeOff> timeOff;

  /// The salon's card is read only when the specialist has no hours of their own.
  static Future<BeautyHours> read(BeautyProApi api, String partnerId) async {
    final own = await api.schedule();
    return BeautyHours(own, own.days.isEmpty ? await api.salon(partnerId) : null);
  }

  Iterable<ProInterval> open(int weekday) => hours.where((h) => h.weekday == weekday);

  /// No hours at all means the week is unknown, not that every day is off.
  bool dayOff(int weekday) => hours.isNotEmpty && open(weekday).isEmpty;

  /// Null without time off on [day]; empty when it takes the whole working day; else its «13:00–15:00» parts.
  String? absence(DateTime day) {
    final midnight = dateOf(day), next = DateTime(day.year, day.month, day.day + 1);
    DateTime at(String time) =>
        DateTime(day.year, day.month, day.day, int.parse(time.substring(0, 2)), int.parse(time.substring(3, 5)));
    final work = open(day.weekday).toList();
    final from = work.isEmpty ? midnight : work.map((h) => at(h.start)).reduce((a, b) => a.isBefore(b) ? a : b);
    final to = work.isEmpty ? next : work.map((h) => at(h.end)).reduce((a, b) => a.isAfter(b) ? a : b);
    final parts = <String>[];
    for (final t in timeOff) {
      if (!t.start.isBefore(to) || !t.end.isAfter(from)) continue;
      if (!t.start.isAfter(from) && !t.end.isBefore(to)) return '';
      final start = t.start.isAfter(midnight) ? t.start : midnight;
      final end = t.end.isBefore(next) ? clock(t.end) : '24:00';
      parts.add('${clock(start)}–$end');
    }
    return parts.isEmpty ? null : parts.join(', ');
  }
}
