import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'schedule_day_row.dart';
import 'schedule_job_title_row.dart';
import 'schedule_time_rail.dart';
import 'strings.dart';

import 'schedule_widgets.dart';
import 'pro_palette.dart';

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
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The decorative tile is dropped at large text scales so labels keep the width.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final today = scheduleDay(DateTime.now());
    final isToday = selected == today;
    final dateLabel = isToday
        ? '${s['today']}, ${formatDayLong(s.lang, selected)}'
        : formatDayLong(s.lang, selected);

    (Color, Color) tint(JobStatus status) {
      if (status == JobStatus.cancelled) {
        return (
          dark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC),
          dark ? const Color(0xFFFF8A80) : ProPalette.alertRed,
        );
      }
      final done = status == JobStatus.completed || status == JobStatus.inProgress;
      return (
        done
            ? (dark ? ProPalette.tileDark : ProPalette.tileMint)
            : (dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB)),
        ScheduleDayRow.accent(status, dark: dark),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('day-prev'),
              tooltip: s['a11yPrevDay'],
              onPressed: () =>
                  onSelect(selected.subtract(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: InkWell(
                key: const Key('day-picker'),
                borderRadius: BorderRadius.circular(999),
                onTap: onPickDay,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: z.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: z.outline.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        color: ScheduleDayRow.green(dark),
                        size: 22,
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          dateLabel,
                          key: const Key('day-label'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyLarge?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: ZSpace.xs),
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
        const SizedBox(height: ZSpace.md),
        if (jobs.isEmpty)
          ZCard(
            key: const Key('schedule-empty'),
            child: Text(
              s['noJobsDay'],
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          )
        else
          for (var i = 0; i < jobs.length; i++)
            ScheduleTimeRail(
              time: jobs[i].slot,
              color: tint(jobs[i].status).$2,
              last: i == jobs.length - 1,
              child: Material(
                      color: tint(jobs[i].status).$1,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        key: Key('schedule-job-${jobs[i].id}'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onOpenJob(jobs[i]),
                        child: Padding(
                          padding: const EdgeInsets.all(ZSpace.sm),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!largeText) ...[
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(
                                      alpha: dark ? 0.12 : 0.7,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.build_outlined,
                                    color: tint(jobs[i].status).$2,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: ZSpace.sm),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ScheduleJobTitleRow(
                                      title:
                                          jobs[i].orderNumber ??
                                          jobs[i].serviceTitle,
                                      status: jobs[i].status,
                                      statusLabel: statusLabel(
                                        s,
                                        jobs[i].status,
                                      ),
                                    ),
                                    if (jobs[i].orderNumber != null)
                                      Text(
                                        jobs[i].serviceTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.bodySmall?.copyWith(
                                          color: z.muted,
                                        ),
                                      ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: z.muted,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            jobs[i].address,
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall?.copyWith(
                                              color: z.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.schedule_outlined,
                                          size: 14,
                                          color: z.muted,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            formatTimeRange(
                                              jobs[i].slot,
                                              jobs[i].slotEnd,
                                            ),
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall?.copyWith(
                                              color: z.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
        const SizedBox(height: ZSpace.md),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const Key('schedule-add-time'),
            onPressed: onOpenAvailability,
            icon: const Icon(Icons.event_available_outlined),
            label: Text(
              s['addAvailableTime'],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: ProPalette.forest,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
