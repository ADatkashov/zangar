import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_summary.dart';
import 'strings.dart';

/// «График установлен компанией / Изменяется в ZANGAR Business» (ref 59).
class CompanyOwnsScheduleCard extends StatelessWidget {
  const CompanyOwnsScheduleCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return _Block(
      icon: Icons.work_outline,
      color: z.primary,
      fill: z.card,
      border: z.outline.withValues(alpha: 0.6),
      title: s['scheduleByCompany'],
      lines: [s['scheduleByCompanyHint']],
    );
  }
}

/// Selected day of ref 59: working hours, then the hours after the schedule ends.
class WorkDayBlocks extends StatelessWidget {
  const WorkDayBlocks({super.key, required this.day});

  /// Null on a day off.
  final ProScheduleDay? day;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final day = this.day;
    Widget unavailable(List<String> lines) => _Block(
      key: const Key('work-block-unavailable'),
      icon: Icons.lock_outline,
      color: z.danger,
      fill: z.danger.withValues(alpha: 0.1),
      title: s['legendUnavailable'],
      lines: lines,
    );
    if (day == null) return unavailable([s['closedDay']]);
    return Column(
      children: [
        _Block(
          key: const Key('work-block-hours'),
          icon: Icons.work_outline,
          color: z.primary,
          fill: z.primary.withValues(alpha: 0.1),
          title: s['workingTime'],
          lines: ['${day.start} – ${day.end}'],
        ),
        if (day.end.compareTo('24:00') < 0 && day.end != '00:00') ...[
          const SizedBox(height: ZSpace.sm),
          unavailable([s['outsideSchedule'], '${day.end} – 24:00']),
        ],
      ],
    );
  }
}

/// Bottom summary card of ref 59 (no break row: the contract has none).
class WorkScheduleCard extends StatelessWidget {
  const WorkScheduleCard({super.key, required this.days});
  final List<ProScheduleDay> days;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_outlined, color: z.primary),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(s['myWorkSchedule'], style: t.titleMedium)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          WorkScheduleSummary(days: days),
          const SizedBox(height: ZSpace.sm),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: z.muted),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['scheduleChangeHint'], style: t.bodySmall?.copyWith(color: z.ink))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    super.key,
    required this.icon,
    required this.color,
    required this.fill,
    required this.title,
    required this.lines,
    this.border,
  });
  final Color? border;
  final IconData icon;
  final Color color;
  final Color fill;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return MergeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          border: border == null ? null : Border.all(color: border!),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: z.ink)),
                  for (final l in lines) Text(l, style: t.bodySmall?.copyWith(color: z.ink)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
