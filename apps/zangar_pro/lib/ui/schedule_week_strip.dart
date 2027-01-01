import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_format.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

/// Week switcher «8 – 14 декабря 2026» and the seven day chips (refs 58/59).
class ScheduleWeekStrip extends StatelessWidget {
  const ScheduleWeekStrip({
    super.key,
    required this.selected,
    required this.onSelect,
    this.jobs = const [],
  });
  final DateTime selected;
  final List<Job> jobs;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final monday = selected.subtract(Duration(days: selected.weekday - 1));
    final weekDays = [
      for (var i = 0; i < 7; i++) monday.add(Duration(days: i)),
    ];
    Widget arrow(String key, String tooltip, IconData icon, int days) => IconButton(
      key: Key(key),
      tooltip: s[tooltip],
      onPressed: () => onSelect(scheduleDay(selected.add(Duration(days: days)))),
      icon: Icon(icon),
    );
    return Column(
      children: [
        Row(
          children: [
            arrow('week-prev', 'a11yPrevWeek', Icons.chevron_left, -7),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatWeekRange(s.lang, weekDays.first, weekDays.last),
                  key: const Key('week-range'),
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: zV31FontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            arrow('week-next', 'a11yNextWeek', Icons.chevron_right, 7),
          ],
        ),
        Row(
          children: [
            for (final d in weekDays) Expanded(child: _chip(s, d)),
          ],
        ),
      ],
    );
  }

  Widget _chip(Strings s, DateTime d) {
    final count = jobsOnDay(jobs, d).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: ScheduleDayChip(
          key: Key('schedule-day-${d.day}-${d.month}'),
          weekday: weekdayShort(s.lang, d.weekday),
          day: d.day,
          semanticsLabel: [
            formatWeekdayDate(s.lang, d),
            if (count > 0) formatOrdersCount(s, count),
          ].join(', '),
          selected: scheduleDay(d) == selected,
          weekend: d.weekday >= 6,
          onTap: () => onSelect(scheduleDay(d)),
        ),
      ),
    );
  }
}
