import '../orders/models.dart';
import '../ui/strings.dart';

/// Compact week range: consecutive days with identical hours group into «Пн–Сб, 09:00–19:00».
String formatSchedule(Strings s, List<WorkDay> days) {
  final byWeekday = <int, WorkDay>{for (final d in days) d.weekday: d};
  final groups = <String>[];
  var start = 1;
  while (start <= 7) {
    final first = byWeekday[start];
    if (first == null) {
      start++;
      continue;
    }
    var end = start;
    while (end < 7) {
      final next = byWeekday[end + 1];
      if (next == null || next.start != first.start || next.end != first.end) break;
      end++;
    }
    final label = start == end ? s['wd$start'] : '${s['wd$start']}–${s['wd$end']}';
    groups.add('$label, ${first.start}–${first.end}');
    start = end + 1;
  }
  return groups.join('; ');
}
