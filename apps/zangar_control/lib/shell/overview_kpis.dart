import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../ui/strings.dart';
import 'overview_stats.dart';
import '../ui/control_palette.dart';
import '../net/server_caps.dart';

class OverviewKpis extends StatelessWidget {
  const OverviewKpis({
    super.key,
    required this.ordersFuture,
    required this.attention,
    required this.clients,
    required this.partners,
    required this.period,
    required this.now,
    required this.report,
    this.onOrders,
  });

  final AsyncSnapshot<List<ControlOrder>?> ordersFuture;
  final DateTime now;
  final DashboardPeriod? report;
  final Future<String?> clients;
  final Future<String?> partners;
  final int? attention;

  /// (length in days, days ago).
  final (int, int) period;
  final VoidCallback? onOrders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final orders = ordersFuture.data;
    final counts = report != null
        ? (current: report!.current, previous: report!.previous)
        : orders == null
        ? null
        : periodCounts(orders, period.$1, period.$2, now);
    final capped = report == null && orders != null && orders.length >= ServerCaps.orders;
    final problems =
        attention ??
        (orders == null ? null : problemOrders(orders, now).length);
    final t = Theme.of(context).textTheme;
    Widget card(
      String label,
      IconData icon,
      Widget value, {
      VoidCallback? onTap,
    }) => ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: controlViolet.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 19, color: controlViolet),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  label,
                  style: t.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: value),
          ),
        ],
      ),
    );
    Widget countValue(Future<String?> future) => FutureBuilder<String?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ZSkeleton(width: 56, height: 28);
        }
        final v = snapshot.data;
        if (v == null) {
          return Text(s['overviewUnavailable'], style: t.bodyMedium);
        }
        return Text(v, style: t.headlineMedium);
      },
    );
    Widget plainValue(int? v) {
      if (report == null &&
          ordersFuture.connectionState != ConnectionState.done) {
        return const ZSkeleton(width: 56, height: 28);
      }
      if (v == null) return Text(s['overviewUnavailable'], style: t.bodyMedium);
      return Text(capped ? '≥$v' : '$v', style: t.headlineMedium);
    }

    Widget ordersValue() {
      if (report == null &&
          ordersFuture.connectionState != ConnectionState.done) {
        return const ZSkeleton(width: 56, height: 28);
      }
      if (counts == null) {
        return Text(s['overviewUnavailable'], style: t.bodyMedium);
      }
      final delta = !capped && counts.previous > 0
          ? ((counts.current - counts.previous) / counts.previous * 100).round()
          : null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            capped ? '≥${counts.current}' : '${counts.current}',
            key: const Key('dash-orders-count'),
            style: t.headlineMedium,
          ),
          if (delta != null) ...[
            const SizedBox(width: ZSpace.xs),
            Icon(
              delta >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
              size: 15,
              color: delta >= 0
                  ? const Color(0xFF16A34A)
                  : ZangarColors.of(context).danger,
            ),
            Text(
              '$delta%',
              style: t.bodySmall?.copyWith(
                color: delta >= 0
                    ? const Color(0xFF16A34A)
                    : ZangarColors.of(context).danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      );
    }

    Widget ordersCard() => card(
      s['tabOrders'],
      Icons.receipt_long_outlined,
      ordersValue(),
      onTap: onOrders,
    );
    Widget clientsCard() =>
        card(s['tabClients'], Icons.people_outline, countValue(clients));
    Widget businessCard() =>
        card(s['tabBusiness'], Icons.business_outlined, countValue(partners));
    Widget problemsCard() => card(
      s['dashNeedsAttention'],
      Icons.warning_amber_outlined,
      plainValue(problems),
      onTap: onOrders,
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final perRow = bounds.maxWidth >= 980
            ? 4
            : bounds.maxWidth >= 560
            ? 2
            : 1;
        final width = (bounds.maxWidth - ZSpace.md * (perRow - 1)) / perRow;
        return Wrap(
          spacing: ZSpace.md,
          runSpacing: ZSpace.md,
          children: [
            SizedBox(width: width, child: ordersCard()),
            SizedBox(width: width, child: clientsCard()),
            SizedBox(width: width, child: businessCard()),
            SizedBox(width: width, child: problemsCard()),
          ],
        );
      },
    );
  }
}
