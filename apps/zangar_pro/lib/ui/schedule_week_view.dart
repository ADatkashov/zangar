import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_format.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

/// V3.1 week view: one row a day with its number of orders, or why it has none.
class ScheduleWeekView extends StatelessWidget {
  const ScheduleWeekView({
    super.key,
    required this.selected,
    required this.jobs,
    required this.companyDays,
    required this.onSelect,
    required this.onOpenDay,
  });

  final DateTime selected;
  final List<Job> jobs;
  final List<ProScheduleDay>? companyDays;

  /// Moves to another week.
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final monday = DateTime(selected.year, selected.month, selected.day - selected.weekday + 1);
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    DateTime shifted(int by) => DateTime(selected.year, selected.month, selected.day + by);
    return Column(
      children: [
        SchedulePeriodHeader(
          title: formatWeekRange(s.lang, days.first, days.last),
          titleKey: const Key('week-range'),
          previousKey: const Key('week-prev'),
          previousLabel: s['a11yPrevWeek'],
          onPrevious: () => onSelect(shifted(-7)),
          nextKey: const Key('week-next'),
          nextLabel: s['a11yNextWeek'],
          onNext: () => onSelect(shifted(7)),
        ),
        for (final d in days) _row(context, s, d),
      ],
    );
  }

  Widget _row(BuildContext context, Strings s, DateTime d) {
    final z = ZV31.of(context);
    final count = jobsOnDay(jobs, d).length;
    final company = companyDays;
    final off = company != null && company.isNotEmpty && !company.any((c) => c.weekday == d.weekday);
    final value = count > 0 ? formatOrdersCount(s, count) : s[off ? 'closedDay' : 'scheduleNoJobs'];
    final today = d == scheduleDay(CityTime.now());
    final month = formatDayLong(s.lang, d).split(' ').last;
    final title = '${weekdayShort(s.lang, d.weekday)}, ${d.day} ${month.substring(0, 3)}';
    return Semantics(
      key: Key('schedule-day-${d.day}-${d.month}'),
      container: true,
      button: true,
      selected: d == selected,
      label: '${formatWeekdayDate(s.lang, d)}, $value',
      onTap: () => onOpenDay(d),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onOpenDay(d),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 74),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  today ? '$title · ${s['today'].toLowerCase()}' : title,
                  style: ZV31Text.subtitle.copyWith(color: z.ink),
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.4),
                child: Text(value, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
              ),
              const SizedBox(width: 12),
              ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
