import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';

/// Local midnight of [d].
DateTime scheduleDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Jobs starting on [day], earliest first.
List<Job> jobsOnDay(List<Job> jobs, DateTime day) {
  final d = scheduleDay(day);
  return jobs.where((j) => scheduleDay(j.slot) == d).toList()
    ..sort((a, b) => a.slot.compareTo(b.slot));
}

class ScheduleDayChip extends StatelessWidget {
  const ScheduleDayChip({
    super.key,
    required this.weekday,
    required this.day,
    required this.selected,
    required this.onTap,
    this.weekend = false,
  });
  final bool weekend;
  final String weekday;
  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      label: '$weekday $day',
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.xs,
            vertical: ZSpace.xs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF007048)
                : (weekend
                      ? (Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF3A1D1D)
                            : const Color(0xFFFDEDEC))
                      : z.card),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? const Color(0xFF007048)
                  : z.outline.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? const Color(0xFFD33B33) : z.muted),
                  fontWeight: selected || weekend ? FontWeight.w700 : null,
                ),
              ),
              Text(
                '$day',
                style: t.titleMedium?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? const Color(0xFFD33B33) : null),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Day / Week / Month switch of refs 56-58: grey track, selected segment deep emerald with white text.
class ScheduleModeSwitch extends StatelessWidget {
  const ScheduleModeSwitch({
    super.key,
    required this.mode,
    required this.labels,
    required this.onChanged,
  });
  final String mode;
  final Map<String, String> labels;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF242A30) : const Color(0xFFE9E9EB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final e in labels.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: mode == e.key,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: mode == e.key
                          ? const Color(0xFF007048)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      e.value,
                      key: Key('schedule-mode-${e.key}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: mode == e.key ? Colors.white : z.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Selected-day order row of refs 56/58: time, tool tile, number + service + address, status pill.
class ScheduleDayRow extends StatelessWidget {
  const ScheduleDayRow({super.key, required this.job, required this.onTap});
  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final done =
        job.status == JobStatus.completed || job.status == JobStatus.inProgress;
    final tile = done
        ? (dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB))
        : (dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB));
    final fg = done ? const Color(0xFF007048) : const Color(0xFF2663BC);
    return Material(
      color: z.card,
      borderRadius: BorderRadius.circular(14),
      elevation: 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, color: fg, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.orderNumber == null
                          ? job.serviceTitle
                          : '№ ${job.orderNumber}',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                      ),
                    ),
                    if (job.orderNumber != null)
                      Text(
                        job.serviceTitle,
                        style: TextStyle(fontSize: 14, color: z.ink),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.schedule_outlined, size: 15, color: z.muted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formatTimeRange(job.slot, job.slotEnd),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: z.muted),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: z.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            job.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: z.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: ProStatusPill(
                  status: job.status,
                  label: statusLabel(s, job.status),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
