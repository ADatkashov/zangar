import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../ui/order_presentation.dart' show orderStatusKind, orderStatusLabel;
import '../ui/strings.dart';
import 'overview_stats.dart';
import '../ui/control_palette.dart';

class LatestOrders extends StatelessWidget {
  const LatestOrders({
    super.key,
    required this.orders,
    required this.loaded,
    this.onTap,
  });
  final List<ControlOrder>? orders;
  final bool loaded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    if (!loaded) return const ZCard(child: ZSkeleton(height: 96));
    final list = orders;
    if (list == null) {
      return ZCard(
        key: const Key('dash-latest-unavailable'),
        child: Text(s['overviewUnavailable'], style: t.bodyMedium),
      );
    }
    final latest = latestOrders(list, 5);
    return ZCard(
      key: const Key('dash-latest'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['dashLatest'], style: t.titleMedium)),
              if (onTap != null)
                TextButton(onPressed: onTap, child: Text(s['dashAllOrders'])),
            ],
          ),
          if (latest.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            for (final o in latest)
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: controlViolet
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.build_outlined,
                          size: 20,
                          color: controlViolet,
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.serviceTitle,
                              style: t.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${o.partnerName} · ${_fmt(o.slot)}',
                              style: t.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      ZStatusBadge(
                        kind: orderStatusKind(o.status),
                        label: orderStatusLabel(s, o.status),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class QueueSummary extends StatelessWidget {
  const QueueSummary({
    super.key,
    required this.title,
    required this.icon,
    required this.count,
    required this.limit,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Future<int?> count;
  final int limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.titleMedium)),
              const SizedBox(width: ZSpace.sm),
              Icon(icon, color: colors.primary),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          FutureBuilder<int?>(
            future: count,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const ZSkeleton(width: 48);
              }
              final value = snapshot.data;
              if (value == null) {
                return Text(
                  s['overviewUnavailable'],
                  style: t.bodyMedium?.copyWith(color: colors.muted),
                );
              }
              return Text(
                value >= limit ? '≥$value' : '$value',
                style: t.headlineMedium,
              );
            },
          ),
        ],
      ),
    );
  }
}
