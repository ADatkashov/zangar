import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../../orders/orders_api.dart';
import '../../shell/overview_stats.dart';
import '../amount_format.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../orders_screen.dart' show orderStatusKind, orderStatusLabel;
import '../strings.dart';
import 'analytics_charts.dart';
import 'analytics_week.dart';

/// Overview tab (slots 088-089): KPIs, dynamics, status/category donuts, cities,
/// top companies and the latest orders, all over the loaded newest-first samples.
class AnalyticsOverviewTab extends StatelessWidget {
  const AnalyticsOverviewTab({super.key, required this.sample, required this.orders, this.periodNote = true});
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  /// Shown while the retention/report tabs (real period filters) are unavailable.
  final bool periodNote;

  static const _days = 14;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final completed = orders.where((o) => o.status == 'completed').length;
    final lost = orders.where((o) => o.status == 'cancelled' || o.status == 'declined').length;
    final doneShare = orders.isEmpty ? 0 : (completed * 100 / orders.length).round();
    final lostShare = orders.isEmpty ? 0 : (lost * 100 / orders.length).round();

    final byCity = <String, int>{};
    final byCategory = <String, int>{};
    final byPartner = <String, int>{};
    for (final o in orders) {
      byCity[o.city ?? '—'] = (byCity[o.city ?? '—'] ?? 0) + 1;
      final cat = o.categoryId == null ? '—' : (sample.categoryNames[o.categoryId] ?? o.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }

    final anchor = orders.isEmpty
        ? DateTime.now()
        : orders
              .map((o) => DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day))
              .reduce((a, b) => a.isAfter(b) ? a : b);
    final days = dailyCounts(orders, _days, DateTime.now());
    final dates = [for (var i = 0; i < _days; i++) DateTime(anchor.year, anchor.month, anchor.day - (_days - 1 - i))];
    final paid = sample.payments.where((p) => const {'succeeded', 'partially_refunded', 'refunded'}.contains(p.status));
    final averagePayment = paid.isEmpty ? null : (paid.fold<int>(0, (a, p) => a + p.amountTenge) / paid.length).round();
    // Clients with a second order among those who ordered at all; the loaded client list carries the counts.
    final buyers = sample.clients.where((c) => c.orders > 0).length;
    final repeat = buyers == 0 ? null : (sample.clients.where((c) => c.orders > 1).length * 100 / buyers).round();

    Widget bars(Key key, String title, Map<String, int> counts, int n, String Function(String) label) {
      final top = anaTop(counts, n);
      return V31Card(
        key: key,
        title: title,
        child: top.isEmpty
            ? V31Note(s['dashNoOrders'])
            : Column(
                children: [for (final e in top) V31BarLine(label: label(e.key), count: e.value, max: top.first.value)],
              ),
      );
    }

    final recent = [...orders]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final recentCard = V31Card(
      key: const Key('ana-recent-orders'),
      title: s['anaRecent'],
      child: recent.isEmpty
          ? V31Note(s['dashNoOrders'])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final o in recent.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.orderNumber.isEmpty ? o.serviceTitle : '${o.orderNumber} · ${o.serviceTitle}',
                          style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            V31Note(formatWhen(s.lang, o.createdAt)),
                            ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );

    final statuses = statusCounts(orders);
    final gutter = v31Gutter(context);
    const gap = SizedBox(height: 12);
    return ListView(
      key: const Key('ana-scroll'),
      padding: EdgeInsets.all(gutter),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V31KpiRow(
              children: [
                V31Kpi(key: const Key('kpi-ana-orders'), label: s['anaOrders'], value: '${orders.length}'),
                V31Kpi(key: const Key('kpi-ana-done'), label: s['anaDoneShare'], value: '$doneShare%'),
                V31Kpi(
                  key: const Key('kpi-ana-gmv'),
                  label: sample.ledgerIncomplete ? s['anaGmvList'] : l['pay.v31.turnoverPaid'],
                  value: formatTenge(sample.gmvTenge),
                ),
                V31Kpi(key: const Key('kpi-ana-average'), label: s['anaAverage'], value: formatTenge(averagePayment)),
                V31Kpi(
                  key: const Key('kpi-ana-repeat'),
                  label: l['pay.v31.repeat'],
                  value: repeat == null ? '—' : '$repeat%',
                ),
              ],
            ),
            gap,
            V31Card(
              key: const Key('ana-dynamics'),
              title: l['pay.v31.dynamics14'],
              child: orders.isEmpty
                  ? V31Note(s['dashNoOrders'])
                  : V31DayBars(
                      semantics:
                          '${s['anaDynamics']}: ${days.fold<int>(0, (a, b) => a + b)}, '
                          '${s['anaPeak']} ${days.fold<int>(0, (a, b) => a > b ? a : b)}',
                      values: days,
                      valueLabels: [for (final d in days) '$d'],
                      dayLabels: [for (final d in dates) '${d.day}'],
                    ),
            ),
            gap,
            V31Pair(
              first: bars(const Key('ana-by-categories'), s['anaByCategories'], byCategory, 5, (name) => name),
              second: bars(const Key('ana-top-partners'), s['anaTopPartners'], byPartner, 5, (name) => name),
            ),
            gap,
            // Figures the frame has no tile for stay below it.
            V31KpiRow(
              children: [
                V31Kpi(key: const Key('kpi-ana-cancelled'), label: s['anaCancelled'], value: '$lostShare%'),
                V31Kpi(
                  key: const Key('kpi-ana-paid'),
                  label: s['anaPaymentsOk'],
                  value: formatTenge(sample.retainedTenge),
                ),
                if (sample.partners.isNotEmpty || sample.specialists.isNotEmpty)
                  V31Kpi(
                    key: const Key('kpi-ana-partners'),
                    label: s['anaPartnersKpi'],
                    value: '${sample.partners.length} / ${sample.specialists.length}',
                  ),
              ],
            ),
            gap,
            V31Pair(
              first: bars(const Key('ana-by-status'), s['anaByStatus'], statuses, 8, (st) => orderStatusLabel(s, st)),
              second: bars(
                const Key('ana-by-cities'),
                s['anaByCities'],
                byCity,
                8,
                (slug) => sample.cityNames[slug] ?? slug,
              ),
            ),
            gap,
            Semantics(
              header: true,
              child: Text(s['anaPopular'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            ),
            const SizedBox(height: 8),
            AnalyticsPopularServices(orders: orders),
            gap,
            recentCard,
            gap,
            V31Note(s[sample.ledgerIncomplete ? 'anaNoteLedgerGap' : 'anaNote'], key: const Key('ana-note')),
            if (periodNote) ...[const SizedBox(height: 4), V31Note(s['anaNoPeriod'], key: const Key('ana-no-period'))],
          ],
        ),
      ],
    );
  }
}
