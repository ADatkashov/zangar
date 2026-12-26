import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';
import 'pro_palette.dart';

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

/// Read-only «Рабочие дни / Рабочие часы» summary rows (ref 59), derived from the real company schedule.
class WorkScheduleSummary extends StatelessWidget {
  const WorkScheduleSummary({super.key, required this.days});
  final List<ProScheduleDay> days;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: MergeSemantics(
            child: Row(
            children: [
              Icon(icon, size: 20, color: z.primary),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(label, style: t.bodyMedium)),
              Flexible(child: Text(value, textAlign: TextAlign.end, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
            ],
          ),
          ),
        );
    return Column(
      key: const Key('work-schedule-summary'),
      children: [
        row(Icons.event_available_outlined, s['workDaysTitle'], workDaysLabel(s.lang, days)),
        row(Icons.schedule, s['workHoursTitle'], workIntervals(days).join(', ')),
      ],
    );
  }
}

/// Read-only weekday chips (ref 60): filled = working day of the company schedule. Not a control.
class WorkDayChips extends StatelessWidget {
  const WorkDayChips({super.key, required this.days});
  final List<ProScheduleDay> days;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final on = {for (final d in days) d.weekday};
    return Row(
      key: const Key('work-day-chips'),
      children: [
        for (var wd = 1; wd <= 7; wd++) ...[
          if (wd > 1) const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              label: '${weekdayShort(s.lang, wd)}: ${on.contains(wd) ? s['workDaysTitle'] : s['closedDay']}',
              child: ExcludeSemantics(
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on.contains(wd) ? ProPalette.emerald : z.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: on.contains(wd) ? ProPalette.emerald : z.outline),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Text(
                          weekdayShort(s.lang, wd),
                          style: TextStyle(fontWeight: FontWeight.w700, color: on.contains(wd) ? Colors.white : z.muted),
                        ),
                        Icon(
                          on.contains(wd) ? Icons.check_circle : Icons.circle_outlined,
                          size: 16,
                          color: on.contains(wd) ? Colors.white : z.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Read-only list of working intervals (ref 60) from the company schedule.
class WorkIntervalsList extends StatelessWidget {
  const WorkIntervalsList({super.key, required this.days});
  final List<ProScheduleDay> days;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      key: const Key('work-intervals'),
      children: [
        for (final i in workIntervals(days))
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: z.outline),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 20, color: z.primary),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(i, style: t.titleSmall)),
              ],
            ),
          ),
      ],
    );
  }
}
