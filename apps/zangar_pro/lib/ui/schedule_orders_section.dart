import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_day_row.dart';
import 'schedule_format.dart';
import 'schedule_time_rail.dart';
import 'strings.dart';

/// Selected-day orders of the week (ref 58: «Четверг, 11 декабря» + «3 заказа») and month
/// (ref 56: «Заказы на 11 декабря» + «3 заказа») views.
class ScheduleOrdersSection extends StatelessWidget {
  const ScheduleOrdersSection({
    super.key,
    required this.day,
    required this.jobs,
    required this.monthStyle,
    required this.onOpen,
  });
  final DateTime day;
  final List<Job> jobs;
  final bool monthStyle;
  final ValueChanged<Job> onOpen;

  List<Widget> _hourGrid(bool dark) {
    final (from, to) = scheduleHourRange([for (final j in jobs) (j.slot, j.slotEnd)]);
    return [
      for (var h = from; h <= to; h++)
        if (jobs.any((j) => j.slot.hour == h))
          for (final j in jobs.where((j) => j.slot.hour == h))
            ScheduleTimeRail(
              time: j.slot,
              color: ScheduleDayRow.accent(j.status, dark: dark),
              last: true,
              child: _row(j),
            )
        else
          ScheduleHourTick(hour: h),
    ];
  }

  Widget _row(Job j) => ScheduleDayRow(
    key: Key('schedule-job-${j.id}'),
    job: j,
    monthStyle: monthStyle,
    onTap: () => onOpen(j),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final title = monthStyle
        ? s['ordersOnDay'].replaceAll('{date}', formatDayLong(s.lang, day))
        : formatWeekdayDate(s.lang, day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: ZSpace.sm,
          children: [
            Semantics(
              header: true,
              child: Text(
              title,
              key: const Key('schedule-orders-title'),
              style: TextStyle(
                fontFamily: zV31FontFamily,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: z.ink,
                height: 1.25,
              ),
            ),
            ),
            Text(
              formatOrdersCount(s, jobs.length),
              key: const Key('schedule-orders-count'),
              style: TextStyle(fontSize: 15, color: z.muted),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        if (jobs.isEmpty)
          ZCard(
            key: const Key('schedule-empty'),
            child: Text(
              s['noJobsDay'],
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          )
        else if (monthStyle)
          for (final j in jobs)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: _row(j),
            )
        else
          ..._hourGrid(Theme.of(context).brightness == Brightness.dark),
      ],
    );
  }
}
