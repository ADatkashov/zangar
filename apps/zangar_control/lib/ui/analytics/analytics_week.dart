import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../orders/orders_api.dart';
import '../../shell/overview_stats.dart';
import '../strings.dart';
import '../v2_list.dart';
import 'analytics_charts.dart';

/// "Dynamics" of Control Design V2: orders of the last seven days of the loaded sample, one bar a day.
class AnalyticsWeekBars extends StatelessWidget {
  const AnalyticsWeekBars({super.key, required this.orders, required this.anchor});
  final List<ControlOrder> orders;

  /// The day of the last bar.
  final DateTime anchor;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final days = dailyCounts(orders, 7, DateTime.now());
    final peak = days.fold<int>(0, (a, b) => a > b ? a : b);
    String label(int i) {
      final d = anchor.subtract(Duration(days: days.length - 1 - i));
      return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    }

    if (orders.isEmpty) return Text(s['dashNoOrders'], style: t.bodyMedium);
    return Semantics(
      label: '${s['anaDynamics']}: ${days.fold<int>(0, (a, b) => a + b)}, ${s['anaPeak']} $peak',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Container(
                      height: peak == 0 ? 4 : 4 + 72 * days[i] / peak,
                      decoration: BoxDecoration(
                        color: peak > 0 && days[i] == peak ? z.primary : z.primaryContainer,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(label(i), style: t.bodySmall?.copyWith(color: z.muted))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Popular services": the services with the most orders in the loaded sample.
class AnalyticsPopularServices extends StatelessWidget {
  const AnalyticsPopularServices({super.key, required this.orders});
  final List<ControlOrder> orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final byService = <String, int>{};
    for (final o in orders) {
      byService[o.serviceTitle] = (byService[o.serviceTitle] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in anaTop(byService, 4))
          V2Row(leading: const IconTile(icon: Icons.handyman_outlined), title: e.key, subtitle: '${e.value} ${s['cliOrdersUnit']}'),
      ],
    );
  }
}
