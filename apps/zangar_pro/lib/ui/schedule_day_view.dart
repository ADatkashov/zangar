import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'schedule_day_row.dart';
import 'schedule_time_rail.dart';
import 'schedule_format.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'v2.dart';

import 'schedule_widgets.dart';

/// Ref 57 day view: date switcher pill + a vertical timeline of the selected day's jobs,
/// tinted by status. Durations are not in the Pro contract, so cards show the start time.
class ScheduleDayTimeline extends StatelessWidget {
  const ScheduleDayTimeline({
    super.key,
    required this.selected,
    required this.jobs,
    required this.onSelect,
    required this.onPickDay,
    required this.onOpenJob,
    required this.onOpenAvailability,
  });

  final DateTime selected;

  /// Jobs of [selected], sorted by start time.
  final List<Job> jobs;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPickDay;
  final ValueChanged<Job> onOpenJob;
  final VoidCallback onOpenAvailability;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dayText = formatDayLong(s.lang, selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('day-prev'),
              tooltip: s['a11yPrevDay'],
              onPressed: () => onSelect(selected.subtract(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: InkWell(
                key: const Key('day-picker'),
                borderRadius: BorderRadius.circular(12),
                onTap: onPickDay,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          '${monthName(s.lang, selected.month)} ${selected.year}',
                          style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Icon(Icons.expand_more, color: z.muted, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('day-next'),
              tooltip: s['a11yNextDay'],
              onPressed: () => onSelect(selected.add(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Row(
            children: [
              for (var i = -1; i <= 3; i++) Expanded(child: _chip(s, scheduleDay(selected.add(Duration(days: i))))),
            ],
          ),
        ),
        V2Section(s['jobsOnDate'].replaceAll('{d}', dayText), key: const Key('day-label')),
        if (jobs.isEmpty)
          ZCard(
            key: const Key('schedule-empty'),
            child: Text(s['noJobsDay'], style: t.bodyMedium?.copyWith(color: z.muted)),
          )
        else
          for (var i = 0; i < jobs.length; i++)
            ScheduleTimeRail(
              time: jobs[i].slot,
              color: ScheduleDayRow.accent(jobs[i].status, dark: Theme.of(context).brightness == Brightness.dark),
              last: i == jobs.length - 1,
              child: _DayCard(job: jobs[i], onTap: () => onOpenJob(jobs[i])),
            ),
        const SizedBox(height: ZSpace.md),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const Key('schedule-add-time'),
            onPressed: onOpenAvailability,
            icon: const Icon(Icons.event_available_outlined),
            label: Text(s['addAvailableTime'], style: const TextStyle(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: z.primary,
              foregroundColor: z.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(Strings s, DateTime d) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: ScheduleDayChip(
      key: Key('schedule-day-${d.day}-${d.month}'),
      weekday: weekdayShort(s.lang, d.weekday),
      day: d.day,
      semanticsLabel: formatWeekdayDate(s.lang, d),
      selected: d == selected,
      onTap: () => onSelect(d),
    ),
  );
}

/// The V2 entry of the day: white card with an accent edge, «number or service», client and time, status.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.job, required this.onTap});
  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final muted = TextStyle(fontSize: 12.5, color: z.muted, height: 1.3);
    final who = [if (job.customerName != null) job.customerName!, formatTimeRange(job.slot, job.slotEnd)].join(' · ');
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: z.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('schedule-job-${job.id}'),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: z.primary, width: 3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (job.orderNumber != null) Text(job.orderNumber!, style: muted),
                Text(
                  job.serviceTitle,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink),
                ),
                Text(who, style: muted),
                Text(job.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                const SizedBox(height: 6),
                ProStatusPill(status: job.status, label: statusLabel(s, job.status), maxLines: null),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
