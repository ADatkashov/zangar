import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../support/support_sla_api.dart';
import 'control_palette.dart';
import 'kpi_tiles.dart';
import 'strings.dart';
import 'support_triage.dart';

/// SLA figures of the last 30 days, shown with the priority filter (slot 074).
class SupportSlaStats extends StatelessWidget {
  const SupportSlaStats({super.key, required this.stats, required this.failed});
  final SupportSla? stats;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final st = stats;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (st == null) {
      return failed
          ? Text(
              s['supNoData'],
              key: const Key('sla-failed'),
              style: t.bodySmall?.copyWith(color: z.muted),
            )
          : const ZSkeleton(height: 72);
    }
    String avg() {
      final m = st.averageFirstResponseMinutes;
      if (m == null) return '—';
      return m >= 120 ? '${m ~/ 60} ${s['supHourAbbr']}' : '$m ${s['supMinAbbr']}';
    }

    return Column(
      key: const Key('sla-stats'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s['supSlaTitle'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        KpiGrid(
          tiles: [
            KpiTile(
              key: const Key('sla-open'),
              label: s['supSlaOpen'],
              value: '${st.open}',
              icon: Icons.inbox_outlined,
              tint: controlViolet,
            ),
            KpiTile(
              key: const Key('sla-overdue'),
              label: s['supSlaOverdue'],
              value: '${st.overdue}',
              icon: Icons.warning_amber_outlined,
              tint: z.danger,
            ),
            KpiTile(
              key: const Key('sla-avg'),
              label: s['supSlaAvg'],
              value: avg(),
              icon: Icons.timer_outlined,
              tint: controlViolet,
            ),
            KpiTile(
              key: const Key('sla-within'),
              label: s['supSlaWithin'],
              value: st.withinSlaPercent == null ? '—' : '${st.withinSlaPercent}%',
              icon: Icons.track_changes,
              tint: controlGreen,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        Text(
          [
            for (final p in st.byPriority)
              '${priorityLabel(s, p.priority)}: ${p.open} (${s['supSlaNorm']} ${p.slaMinutes} ${s['supMinAbbr']}, ${s['supSlaOverdue'].toLowerCase()} ${p.overdue})',
          ].join('\n'),
          key: const Key('sla-by-priority'),
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
      ],
    );
  }
}
