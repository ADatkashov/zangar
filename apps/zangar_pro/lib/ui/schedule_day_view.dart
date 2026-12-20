import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart' show hhmm;
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';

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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final today = scheduleDay(DateTime.now());
    final isToday = selected == today;
    final dateLabel = isToday
        ? '${s['today']}, ${formatDayLong(s.lang, selected)}'
        : formatDayLong(s.lang, selected);

    (Color, Color, Color) tint(JobStatus status) => switch (status) {
      JobStatus.completed || JobStatus.inProgress => (
        dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB),
        const Color(0xFF007048),
        const Color(0xFF007048),
      ),
      JobStatus.arrived || JobStatus.enRoute => (
        dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB),
        const Color(0xFF2663BC),
        const Color(0xFF2663BC),
      ),
      JobStatus.cancelled => (
        dark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC),
        const Color(0xFFD92D20),
        const Color(0xFFD92D20),
      ),
      _ => (
        dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB),
        const Color(0xFF2663BC),
        const Color(0xFF2663BC),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('day-prev'),
              tooltip: s['scheduleDay'],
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
                      const Icon(
                        Icons.calendar_month_outlined,
                        color: Color(0xFF007048),
                        size: 22,
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          dateLabel,
                          key: const Key('day-label'),
                          maxLines: 1,
                          softWrap: false,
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
              tooltip: s['scheduleDay'],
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
          for (var i = 0; i < jobs.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 46,
                  child: Padding(
                    padding: const EdgeInsets.only(top: ZSpace.sm),
                    child: Text(
                      hhmm(jobs[i].slot),
                      textAlign: TextAlign.right,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Column(
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      margin: const EdgeInsets.only(top: 14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tint(jobs[i].status).$3,
                      ),
                    ),
                    if (i < jobs.length - 1)
                      Container(
                        width: 2,
                        height: 64,
                        color: z.outline.withValues(alpha: 0.7),
                      ),
                  ],
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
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
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            jobs[i].orderNumber ??
                                                jobs[i].serviceTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.titleSmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: ZSpace.xs),
                                        Flexible(
                                          child: ProStatusPill(
                                            status: jobs[i].status,
                                            label: statusLabel(
                                              s,
                                              jobs[i].status,
                                            ),
                                          ),
                                        ),
                                      ],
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
                ),
              ],
            ),
          ],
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
              backgroundColor: const Color(0xFF007048),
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
