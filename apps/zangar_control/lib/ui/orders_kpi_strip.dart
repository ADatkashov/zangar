import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'orders_segments.dart';
import 'strings.dart';

/// The five monitoring tiles above the orders list. Every number is computed from the
/// fetched list; the "done today" change is shown only when yesterday has a base.
class OrdersKpiStrip extends StatelessWidget {
  const OrdersKpiStrip({
    super.key,
    required this.orders,
    required this.problemIds,
    required this.now,
  });

  final List<ControlOrder> orders;
  final Set<String> problemIds;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final done = ordersDoneToday(orders, now);
    final accent = z.primary;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: Row(
        children: [
          OrdersKpiTile(
            tileKey: 'kpi-active',
            label: s['ordKpiActive'],
            value: orders.where((o) => o.isOpen).length,
            icon: Icons.shopping_bag_outlined,
            tint: accent,
          ),
          OrdersKpiTile(
            tileKey: 'kpi-work',
            label: s['ordKpiWork'],
            value: orderSegmentCount('active', orders, problemIds),
            icon: Icons.schedule_outlined,
            tint: accent,
          ),
          OrdersKpiTile(
            tileKey: 'kpi-scheduled',
            label: s['ordKpiScheduled'],
            value: orderSegmentCount('scheduled', orders, problemIds),
            icon: Icons.calendar_month_outlined,
            tint: accent,
          ),
          OrdersKpiTile(
            tileKey: 'kpi-done',
            label: s['ordKpiDoneToday'],
            value: done.today,
            icon: Icons.check_circle_outline,
            tint: z.success.fg,
            delta: done.delta,
          ),
          OrdersKpiTile(
            tileKey: 'kpi-problems',
            label: s['ordSegProblems'],
            value: problemIds.length,
            icon: Icons.warning_amber_outlined,
            tint: z.danger,
          ),
        ],
      ),
    );
  }
}

/// One KPI tile of the monitoring strip.
class OrdersKpiTile extends StatelessWidget {
  const OrdersKpiTile({
    super.key,
    required this.tileKey,
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    this.delta,
  });

  final String tileKey;
  final String label;
  final int value;
  final IconData icon;
  final Color tint;
  final String? delta;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 214,
        child: ZCard(
          key: Key(tileKey),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodySmall?.copyWith(color: z.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Text(
                          '$value',
                          style: t.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (delta != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            delta!,
                            style: t.bodySmall?.copyWith(
                              color: z.success.fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
