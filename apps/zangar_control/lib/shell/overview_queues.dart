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
    final large = MediaQuery.textScalerOf(context).scale(16) > 24;
    Widget badge(ControlOrder o) => ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status));
    return ZCard(
      key: const Key('dash-latest'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s['dashLatest'], style: t.titleMedium),
                if (onTap != null)
                  TextButton(onPressed: onTap, child: Text(s['dashAllOrders'])),
              ],
            ),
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
                      if (!large) ...[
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
                      ],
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
                            if (large) badge(o),
                          ],
                        ),
                      ),
                      if (!large) ...[const SizedBox(width: ZSpace.sm), badge(o)],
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
