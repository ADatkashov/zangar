import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../ui/order_presentation.dart' show orderStatusKind, orderStatusLabel;
import '../ui/strings.dart';
import 'overview_stats.dart';
import 'overview_painters.dart';
import '../ui/control_palette.dart';
import '../net/server_caps.dart';

/// Share of [total] as «74,5%» (comma decimal for RU/KK, dot for EN — ref 060 style).
String _percent(Strings s, int value, int total) {
  if (total == 0) return '0%';
  final raw = (value * 100 / total).toStringAsFixed(1);
  return '${s.lang == 'en' ? raw : raw.replaceAll('.', ',')}%';
}

class OverviewCharts extends StatelessWidget {
  const OverviewCharts({
    super.key,
    required this.orders,
    required this.loaded,
    required this.period,
    required this.now,
    required this.report,
  });
  final (int, int) period;
  final DateTime now;
  final DashboardPeriod? report;
  final List<ControlOrder>? orders;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (report == null && !loaded) {
      return const ZCard(
        child: SizedBox(height: 120, child: ZSkeleton(height: 96)),
      );
    }
    final list = orders ?? const <ControlOrder>[];
    if (report == null && orders == null) {
      return ZCard(
        key: const Key('dash-charts-unavailable'),
        child: Text(s['overviewUnavailable'], style: t.bodyMedium),
      );
    }
    final series = dashboardSeries(list, period.$1, period.$2, now);
    final days = report?.buckets ?? series.buckets;
    final counts = report?.statuses ?? statusCounts(series.orders);
    final range = dashboardDates(now, period.$1, period.$2);
    Color colorFor(String status) => switch (orderStatusKind(status)) {
      ZStatusKind.pending => z.pending.fg,
      ZStatusKind.confirmed => controlViolet,
      ZStatusKind.success => controlGreen,
      ZStatusKind.declined => const Color(0xFF9AA1AD),
      ZStatusKind.danger => z.danger,
      ZStatusKind.neutral => z.muted,
    };
    String fmtDay(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    final dynamics = ZCard(
      key: const Key('dash-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['dashDynamics'], style: t.titleMedium)),
              Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: controlViolet,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(s['tabOrders'], style: t.bodySmall),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          if (report == null && list.length >= ServerCaps.orders)
            Text(s['dashCap'], style: t.bodySmall),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            SizedBox(
              height: 132,
              child: CustomPaint(
                painter: OrderDynamicsPainter(days, z.outline),
                size: Size.infinite,
              ),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  period.$1 == 1 ? '00:00' : fmtDay(range.start),
                  style: t.bodySmall,
                ),
                Text(
                  period.$1 == 1 ? '23:00' : fmtDay(range.end),
                  style: t.bodySmall,
                ),
              ],
            ),
          ],
        ],
      ),
    );
    final statuses = ZCard(
      key: const Key('dash-statuses'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['dashStatuses'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            LayoutBuilder(
              builder: (context, bounds) {
                final compact =
                    bounds.maxWidth < 340 ||
                    MediaQuery.textScalerOf(context).scale(16) > 20;
                return Flex(
                  direction: compact ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 132,
                      height: 132,
                      child: CustomPaint(
                        painter: OrderStatusPainter(
                          [
                            for (final e in counts.entries)
                              (colorFor(e.key), e.value),
                          ],
                          totalLabel: s['dashTotal'],
                          ink: t.titleLarge?.color ?? z.ink,
                          muted: z.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: ZSpace.md, height: ZSpace.md),
                    Flexible(
                      flex: compact ? 0 : 1,
                      child: Column(
                        children: [
                          for (final entry in counts.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: colorFor(entry.key),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: ZSpace.sm),
                                  Expanded(
                                    child: Text(
                                      orderStatusLabel(s, entry.key),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${entry.value}',
                                    style: t.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: ZSpace.sm),
                                  SizedBox(
                                    width: 52,
                                    child: Text(
                                      _percent(
                                        s,
                                        entry.value,
                                        counts.values.fold<int>(
                                          0,
                                          (a, b) => a + b,
                                        ),
                                      ),
                                      textAlign: TextAlign.right,
                                      style: t.bodySmall?.copyWith(
                                        color: z.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dynamics,
              const SizedBox(height: ZSpace.md),
              statuses,
            ],
          );
        }
        final width = (bounds.maxWidth - ZSpace.md) * .58;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: width, child: dynamics),
            SizedBox(width: ZSpace.md),
            Expanded(child: statuses),
          ],
        );
      },
    );
  }
}
