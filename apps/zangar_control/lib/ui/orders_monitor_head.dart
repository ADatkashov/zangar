import 'package:material_ui/material_ui.dart';

import '../orders/orders_page_api.dart';
import 'order_v31.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';

/// Status tabs of frame 127:246210: all, in work, scheduled, completed, problems, with server counters. The phone frame
/// (127:246322) draws all, in work and problems without counters.
class OrdersMonitorTabs extends StatelessWidget {
  const OrdersMonitorTabs({
    super.key,
    required this.data,
    required this.selected,
    required this.filtered,
    required this.onSelect,
    this.phone = false,
  });

  final bool phone;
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
      if (c != null) ('in_work', w['ordKpiInWork'], c.inWork),
      if (!phone && c?.scheduled != null) ('scheduled', s['ordSegScheduled'], c!.scheduled),
      if (!phone) ('completed', s['ordSegCompleted'], c?.completed),
      ('problems', s['ordSegProblems'], c?.problems ?? problems),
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
                count: phone ? null : count,
                selected: id == selected,
                onTap: () => onSelect(id),
              ),
            ),
        ],
      ),
    );
  }
}
