import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_day_row.dart';
import 'schedule_format.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

/// V3.1 month view: the calendar with a dot under days with orders, then the chosen day's orders.
class ScheduleMonthView extends StatelessWidget {
  const ScheduleMonthView({
    super.key,
    required this.cursor,
    required this.selected,
    required this.jobs,
    required this.onSelect,
    required this.onCursor,
    required this.onOpenJob,
  });

  final DateTime cursor;
  final DateTime selected;
  final List<Job> jobs;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onCursor;
  final ValueChanged<Job> onOpenJob;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final first = DateTime(cursor.year, cursor.month);
    final leading = first.weekday - 1;
    final weeks = (leading + DateTime(first.year, first.month + 1, 0).day + 6) ~/ 7;
    final dayJobs = jobsOnDay(jobs, selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Column(
            children: [
              SchedulePeriodHeader(
                title: monthLabel(s.lang, first),
                titleKey: const Key('month-range'),
                previousKey: const Key('month-prev'),
                previousLabel: s['a11yPrevMonth'],
                onPrevious: () => onCursor(DateTime(first.year, first.month - 1)),
                nextKey: const Key('month-next'),
                nextLabel: s['a11yNextMonth'],
                onNext: () => onCursor(DateTime(first.year, first.month + 1)),
              ),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var wd = 1; wd <= 7; wd++)
                      Expanded(
                        child: Text(
                          weekdayShort(s.lang, wd),
                          textAlign: TextAlign.center,
                          style: ZV31Text.caption.copyWith(color: z.inkMuted),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              for (var w = 0; w < weeks; w++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(child: _cell(context, DateTime(first.year, first.month, 1 - leading + w * 7 + i))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            formatDayLong(s.lang, selected),
            key: const Key('schedule-orders-title'),
            style: ZV31Text.section.copyWith(color: z.ink),
          ),
        ),
        const SizedBox(height: 4),
        if (dayJobs.isEmpty)
          Padding(
            key: const Key('schedule-empty'),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(s['noJobsDay'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
          )
        else
          for (final j in dayJobs) ScheduleDayRow(key: Key('schedule-job-${j.id}'), job: j, onTap: () => onOpenJob(j)),
      ],
    );
  }

  /// One day; the days of the neighbouring months are greyed and lead to their month.
  Widget _cell(BuildContext context, DateTime date) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final inMonth = date.month == cursor.month;
    final isSelected = date == selected && inMonth;
    final count = jobsOnDay(jobs, date).length;
    final radius = BorderRadius.circular(z.radiusControl);
    final color = isSelected ? z.onPrimary : (inMonth ? z.ink : z.inkMuted);
    void choose() {
      onSelect(date);
      if (!inMonth) onCursor(DateTime(date.year, date.month));
    }

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: [formatWeekdayDate(s.lang, date), if (count > 0) formatOrdersCount(s, count)].join(', '),
      child: Center(
        child: Material(
          color: isSelected ? z.primary : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: date == scheduleDay(CityTime.now()) && !isSelected ? BorderSide(color: z.controlBorder) : BorderSide.none,
          ),
          child: InkWell(
            key: Key('schedule-month-day-${date.day}-${date.month}'),
            borderRadius: radius,
            onTap: choose,
            child: ExcludeSemantics(
            child: SizedBox(
              width: 48,
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${date.day}', style: ZV31Text.body.copyWith(color: color, height: 1.2)),
                  if (count > 0 && inMonth)
                    Container(
                      width: 4,
                      height: 4,
                      margin: const EdgeInsets.only(top: 2),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: isSelected ? z.onPrimary : z.primary),
                    ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
