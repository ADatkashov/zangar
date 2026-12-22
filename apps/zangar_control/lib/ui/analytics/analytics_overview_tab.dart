import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../../orders/orders_api.dart';
import '../../shell/overview_stats.dart';
import '../amount_format.dart';
import '../orders_screen.dart' show orderStatusKind, orderStatusLabel;
import '../section_layout.dart';
import '../strings.dart';
import 'analytics_widgets.dart';

/// Overview tab (slots 088-089): KPIs, dynamics, status/category donuts, cities,
/// top companies and the latest orders, all over the loaded newest-first samples.
class AnalyticsOverviewTab extends StatelessWidget {
  const AnalyticsOverviewTab({
    super.key,
    required this.sample,
    required this.orders,
  });
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  static String _day(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final now = DateTime.now();
    final days = dailyCounts(orders, 14, now);
    final counts = statusCounts(orders);
    final completed = orders.where((o) => o.status == 'completed').length;
    final lost = orders
        .where((o) => o.status == 'cancelled' || o.status == 'declined')
        .length;
    final doneShare = orders.isEmpty
        ? 0
        : (completed * 100 / orders.length).round();
    final lostShare = orders.isEmpty ? 0 : (lost * 100 / orders.length).round();

    final byCity = <String, int>{};
    final byCategory = <String, int>{};
    final byPartner = <String, int>{};
    for (final o in orders) {
      byCity[o.city ?? '—'] = (byCity[o.city ?? '—'] ?? 0) + 1;
      final cat = o.categoryId == null
          ? '—'
          : (sample.categoryNames[o.categoryId] ?? o.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }

    Color colorFor(String status) => switch (orderStatusKind(status)) {
      ZStatusKind.pending => z.pending.fg,
      ZStatusKind.confirmed => anaViolet,
      ZStatusKind.success => anaGreen,
      ZStatusKind.declined => anaOtherColor,
      ZStatusKind.danger => z.danger,
      ZStatusKind.neutral => z.muted,
    };

    final anchor = orders.isEmpty
        ? now
        : orders
              .map(
                (o) => DateTime(
                  o.createdAt.year,
                  o.createdAt.month,
                  o.createdAt.day,
                ),
              )
              .reduce((a, b) => a.isAfter(b) ? a : b);
    final peak = days.isEmpty ? 0 : days.reduce((a, b) => a > b ? a : b);

    final dynamics = ZCard(
      key: const Key('ana-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaDynamics'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (orders.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            Text(
              '${s['anaPeak']}: $peak',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
            const SizedBox(height: ZSpace.xs),
            Semantics(
              label:
                  '${s['anaDynamics']}: ${days.fold<int>(0, (a, b) => a + b)}, ${s['anaPeak']} $peak',
              excludeSemantics: true,
              child: SizedBox(
                height: 140,
                child: CustomPaint(
                  painter: AreaPainter(days),
                  size: Size.infinite,
                ),
              ),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _day(anchor.subtract(const Duration(days: 13))),
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Flexible(
                  child: Text(
                    _day(anchor),
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    final byStatus = ZCard(
      key: const Key('ana-by-status'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaByStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            AnaDonut(
              slices: [
                for (final e in counts.entries)
                  DonutSlice(
                    orderStatusLabel(s, e.key),
                    e.value,
                    colorFor(e.key),
                  ),
              ],
              centerValue: '${orders.length}',
              centerLabel: s['anaOrdersUnit'],
            ),
        ],
      ),
    );

    // Top 5 categories get palette colours, the remainder folds into "other".
    final catTop = anaTop(byCategory, 5);
    final catRest =
        byCategory.values.fold<int>(0, (a, b) => a + b) -
        catTop.fold<int>(0, (a, e) => a + e.value);
    final byCategories = ZCard(
      key: const Key('ana-by-categories'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaByCategories'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (byCategory.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            AnaDonut(
              slices: [
                for (var i = 0; i < catTop.length; i++)
                  DonutSlice(catTop[i].key, catTop[i].value, anaPalette[i]),
                if (catRest > 0)
                  DonutSlice(s['anaOther'], catRest, anaOtherColor),
              ],
              centerValue: '${orders.length}',
              centerLabel: s['anaOrdersUnit'],
            ),
        ],
      ),
    );

    final byCities = AnaGroupCard(
      key: const Key('ana-by-cities'),
      title: s['anaByCities'],
      rows: anaTop(byCity, 8),
      label: (slug) => sample.cityNames[slug] ?? slug,
      total: orders.length,
      emptyText: s['dashNoOrders'],
    );
    final topPartners = AnaGroupCard(
      key: const Key('ana-top-partners'),
      title: s['anaTopPartners'],
      rows: anaTop(byPartner, 8),
      label: (name) => name,
      total: orders.length,
      emptyText: s['dashNoOrders'],
    );

    final recent = [...orders]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final recentCard = ZCard(
      key: const Key('ana-recent-orders'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['anaRecent'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (recent.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            for (final o in recent.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.orderNumber.isEmpty
                                ? o.serviceTitle
                                : '${o.orderNumber} · ${o.serviceTitle}',
                            style: t.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            formatWhen(s.lang, o.createdAt),
                            style: t.bodySmall?.copyWith(color: z.muted),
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
        ],
      ),
    );

    return ListView(
      key: const Key('ana-scroll'),
      padding: EdgeInsets.zero,
      children: [
        KpiStrip(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm,
            ZSpace.md,
            0,
          ),
          children: [
            anaKpi(
              context,
              'kpi-ana-orders',
              s['anaOrders'],
              '${orders.length}',
              Icons.receipt_long_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-done',
              s['anaDoneShare'],
              '$doneShare%',
              Icons.check_circle_outline,
              anaGreen,
            ),
            anaKpi(
              context,
              'kpi-ana-cancelled',
              s['anaCancelled'],
              '$lostShare%',
              Icons.cancel_outlined,
              z.danger,
            ),
            anaKpi(
              context,
              'kpi-ana-gmv',
              s['anaGmv'],
              formatTenge(sample.totals['gmvTenge']),
              Icons.payments_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-paid',
              s['anaPaymentsOk'],
              formatTenge(sample.totals['retainedTenge']),
              Icons.account_balance_wallet_outlined,
              anaGreen,
            ),
            if (sample.partners.isNotEmpty || sample.specialists.isNotEmpty)
              anaKpi(
                context,
                'kpi-ana-partners',
                s['anaPartnersKpi'],
                '${sample.partners.length} / ${sample.specialists.length}',
                Icons.business_outlined,
                anaViolet,
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dynamics,
              const SizedBox(height: ZSpace.md),
              LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: byStatus),
                        const SizedBox(width: ZSpace.md),
                        Expanded(child: byCategories),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      byStatus,
                      const SizedBox(height: ZSpace.md),
                      byCategories,
                    ],
                  );
                },
              ),
              const SizedBox(height: ZSpace.md),
              byCities,
              const SizedBox(height: ZSpace.md),
              topPartners,
              const SizedBox(height: ZSpace.md),
              recentCard,
              const SizedBox(height: ZSpace.md),
              Text(
                s['anaNote'],
                key: const Key('ana-note'),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: ZSpace.xs),
              Text(
                s['anaNoPeriod'],
                key: const Key('ana-no-period'),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
