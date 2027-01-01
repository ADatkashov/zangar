import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_page_api.dart';
import 'control_palette.dart';
import 'order_v31.dart';
import 'kpi_tiles.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';

/// Monitoring tiles (ref-062/164): total, in work, completed today, problems, cancelled today. Without server counters
/// (older server) only the two totals the page itself carries are drawn.
class OrdersMonitorTiles extends StatelessWidget {
  const OrdersMonitorTiles({super.key, required this.data, required this.filtered});

  final OrderRowsPage? data;
  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZangarColors.of(context);
    final c = data?.summary;
    KpiTile tile(String key, String label, int value, IconData icon, Color tint) =>
        KpiTile(key: Key(key), label: label, value: '$value', icon: icon, tint: tint);
    return KpiGrid(
      tiles: [
        tile(
          'kpi-total',
          filtered ? w['ordKpiFiltered'] : w['ordKpiTotal'],
          data?.total ?? 0,
          Icons.shopping_bag_outlined,
          controlViolet,
        ),
        if (c != null) tile('kpi-work', w['ordKpiInWork'], c.inWork, Icons.schedule_outlined, controlViolet),
        if (c != null)
          tile('kpi-done-today', w['ordKpiDoneToday'], c.completedToday, Icons.check_circle_outline, z.success.fg),
        tile('kpi-problems', s['ordSegProblems'], data?.problems ?? 0, Icons.warning_amber_outlined, z.danger),
        if (c != null) tile('kpi-cancelled-today', w['ordKpiCancelledToday'], c.cancelledToday, Icons.close, z.danger),
      ],
    );
  }
}

/// Status tabs with server counters (all, new, assigned, in work, completed, problems, cancelled). The status-group tabs
/// need the counters; an older server keeps the three tabs it can filter.
class OrdersMonitorTabs extends StatelessWidget {
  const OrdersMonitorTabs({
    super.key,
    required this.data,
    required this.selected,
    required this.filtered,
    required this.onSelect,
  });

  final OrderRowsPage? data;
  final String selected;
  final bool filtered;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final c = data?.summary;
    final problems = data?.problems;
    final items = <(String, String, int?)>[
      ('all', s['ordSegAll'], c?.all ?? (selected == 'all' && !filtered ? data?.total : null)),
      if (c != null) ('new', w['ordTabNew'], c.created),
      if (c != null) ('assigned', w['ordTabAssigned'], c.assigned),
      if (c != null) ('in_work', w['ordKpiInWork'], c.inWork),
      ('completed', s['ordSegCompleted'], c?.completed),
      ('problems', s['ordSegProblems'], c?.problems ?? problems),
      if (c != null) ('cancelled', w['ordTabCancelled'], c.cancelled),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (id, label, count) in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OrderChip31(
                key: Key('seg-$id'),
                label: label,
                count: count,
                selected: id == selected,
                onTap: () => onSelect(id),
              ),
            ),
        ],
      ),
    );
  }
}
