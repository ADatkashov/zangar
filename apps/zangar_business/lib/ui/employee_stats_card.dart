import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';
import 'employee_card.dart';

class EmployeeStatsCard extends StatelessWidget {
  const EmployeeStatsCard({super.key, required this.stats, required this.failed, required this.onRetry});
  final SpecialistStats? stats;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    if (failed) {
      return ZCard(
        key: const Key('employee-stats'),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s['employeeStatsFailed'],
                key: const Key('employee-stats-failed'),
                style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger),
              ),
            ),
            TextButton(key: const Key('employee-stats-retry'), onPressed: onRetry, child: Text(s['retry'])),
          ],
        ),
      );
    }
    final stats = this.stats;
    if (stats == null) return const ZSkeleton(key: Key('employee-stats-loading'), height: 96);
    final rating = stats.ratingAvg == null
        ? '—'
        : stats.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');
    Widget tile(String value, String label, Key key) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            key: key,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
    // Ref 49 statistics card: three tiles. The on-time tile has no server
    // definition (B11) and renders an honest em dash, never a fabricated %.
    // Active/published counts remain in the identity rating line and orders.
    return EmployeeCard(
      key: const Key('employee-stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.bar_chart_outlined, color: BizColors.brand, size: 22),
              ),
              const SizedBox(width: ZSpace.sm),
              Text(s['employeeStatsTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tile('${stats.completedOrders}', s['statsCompletedShort'], const Key('employee-stat-completed')),
              Container(width: 1, height: 44, color: Theme.of(context).dividerColor),
              tile(rating, s['statsRatingShort'], const Key('employee-stat-rating')),
              Container(width: 1, height: 44, color: Theme.of(context).dividerColor),
              tile('—', s['statsOnTime'], const Key('employee-stat-ontime')),
            ],
          ),
        ],
      ),
    );
  }
}
