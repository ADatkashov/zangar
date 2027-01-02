import '../jobs/models.dart';
import 'strings.dart';

/// «Пн – Пт, Вс»: consecutive working weekdays collapse into a range.
String workDaysLabel(String lang, List<ProScheduleDay> days) {
  final wd = {for (final d in days) d.weekday}.toList()..sort();
  final parts = <String>[];
  var i = 0;
  while (i < wd.length) {
    var j = i;
    while (j + 1 < wd.length && wd[j + 1] == wd[j] + 1) {
      j++;
    }
    final a = weekdayShort(lang, wd[i]);
    parts.add(j - i >= 2 ? '$a – ${weekdayShort(lang, wd[j])}' : [for (var k = i; k <= j; k++) weekdayShort(lang, wd[k])].join(', '));
    i = j + 1;
  }
  return parts.join(', ');
}

/// The distinct start-end intervals of the company schedule, in order of first weekday.
List<String> workIntervals(List<ProScheduleDay> days) {
  final sorted = [...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
  return {for (final d in sorted) '${d.start} – ${d.end}'}.toList();
}
