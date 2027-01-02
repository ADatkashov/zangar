import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../../orders/orders_api.dart';
import '../../shell/overview_stats.dart';
import '../amount_format.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/csv_export_button.dart';
import 'analytics_retention_tab.dart';
import 'analytics_charts.dart';

/// Overview tab (frame 127:247142): period, five figures, the last 14 days, categories and top companies, over the
/// loaded newest-first samples.
class AnalyticsOverviewTab extends StatelessWidget {
  const AnalyticsOverviewTab({super.key, required this.sample, required this.orders, required this.days, required this.onDays, this.csv});
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  /// The selected period, 7, 30 or 90 days.
  final int days;
  final ValueChanged<int> onDays;

  /// The server's orders report of the period; null without analytics access.
  final Future<String> Function(DateTime from, DateTime to)? csv;

  static const _days = 14;

  /// The sample caps of the server lists.
  static const _orderCap = 200, _paymentCap = 500;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final from = DateTime.now().subtract(Duration(days: days));
    final inPeriod = [
      for (final o in orders)
        if (o.createdAt.isAfter(from)) o,
    ];
    final completed = inPeriod.where((o) => o.status == 'completed').length;
    final doneShare = inPeriod.isEmpty ? 0 : (completed * 100 / inPeriod.length).round();

    final byCategory = <String, int>{};
    final byPartner = <String, int>{};
    for (final o in inPeriod) {
      final cat = o.categoryId == null ? '—' : (sample.categoryNames[o.categoryId] ?? o.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }

    final anchor = orders.isEmpty
        ? DateTime.now()
        : orders.map((o) => DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day)).reduce((a, b) => a.isAfter(b) ? a : b);
    final daily = dailyCounts(orders, _days, DateTime.now());
    final dates = [for (var i = 0; i < _days; i++) DateTime(anchor.year, anchor.month, anchor.day - (_days - 1 - i))];
    final paid = [
      for (final p in sample.payments)
        if (const {'succeeded', 'partially_refunded', 'refunded'}.contains(p.status) && (p.createdAt?.isAfter(from) ?? true)) p,
    ];
    final turnover = paid.fold<int>(0, (a, p) => a + p.amountTenge);
    final averagePayment = paid.isEmpty ? null : (turnover / paid.length).round();
    // A full list that does not reach back to the start of the period does not cover it.
    final cutShort =
        orders.length >= _orderCap && orders.every((o) => o.createdAt.isAfter(from)) ||
        sample.payments.length >= _paymentCap && sample.payments.every((p) => p.createdAt?.isAfter(from) ?? true);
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

    final gutter = v31Gutter(context);
    const gap = SizedBox(height: 12);
    final export = csv;
    return ListView(
      key: const Key('ana-scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(gutter),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                anaPeriodChips(context, s, days, onDays),
                if (export != null)
                  CsvExportButton(
                    key: ValueKey('ana-csv-$days'),
                    label: s['anaCsv'],
                    filename: 'zangar-orders-report.csv',
                    fetch: () => export(from, DateTime.now()),
                  ),
              ],
            ),
            if (cutShort) ...[const SizedBox(height: 8), V31Note(s['anaCut'], key: const Key('ana-cut'))],
            gap,
            V31KpiRow(
              children: [
                V31Kpi(key: const Key('kpi-ana-orders'), label: s['anaOrders'], value: '${inPeriod.length}'),
                V31Kpi(key: const Key('kpi-ana-done'), label: s['anaDoneShare'], value: '$doneShare%'),
                V31Kpi(key: const Key('kpi-ana-gmv'), label: l['pay.v31.turnoverPaid'], value: formatTenge(turnover)),
                V31Kpi(key: const Key('kpi-ana-average'), label: s['anaAverage'], value: formatTenge(averagePayment)),
                V31Kpi(key: const Key('kpi-ana-repeat'), label: l['pay.v31.repeat'], value: repeat == null ? '—' : '$repeat%'),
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
                          '${s['anaDynamics']}: ${daily.fold<int>(0, (a, b) => a + b)}, '
                          '${s['anaPeak']} ${daily.fold<int>(0, (a, b) => a > b ? a : b)}',
                      values: daily,
                      valueLabels: [for (final d in daily) '$d'],
                      dayLabels: [for (final d in dates) '${d.day}'],
                    ),
            ),
            gap,
            V31Pair(
              first: bars(const Key('ana-by-categories'), s['anaByCategories'], byCategory, 5, (name) => name),
              second: bars(const Key('ana-top-partners'), s['anaTopPartners'], byPartner, 5, (name) => name),
            ),
          ],
        ),
      ],
    );
  }
}

/// The phone overview (frame 9615:422217): four figures over everything loaded, with no period, chart or export.
class AnalyticsOverviewPhone extends StatelessWidget {
  const AnalyticsOverviewPhone({super.key, required this.sample, required this.orders});
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    String share(bool Function(ControlOrder o) test) => orders.isEmpty ? '—' : '${(orders.where(test).length * 100 / orders.length).round()} %';
    final paid = [
      for (final p in sample.payments)
        if (const {'succeeded', 'partially_refunded', 'refunded'}.contains(p.status)) p.amountTenge,
    ];
    final average = paid.isEmpty ? null : (paid.fold<int>(0, (a, b) => a + b) / paid.length).round();
    Widget row(String key, String label, String value) => Container(
      key: Key(key),
      constraints: const BoxConstraints(minHeight: 74),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(label, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          ),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Text(value, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
        ],
      ),
    );
    return ListView(
      key: const Key('ana-scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(s['anaPhoneNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ),
        row('kpi-ana-orders', s['anaOrders'], '${orders.length}'),
        row('kpi-ana-done', s['anaDoneShare'], share((o) => o.status == 'completed')),
        row('kpi-ana-average', s['anaAverage'], formatTenge(average)),
        row('kpi-ana-cancelled', s['anaPhoneLost'], share((o) => o.status == 'cancelled' || o.status == 'declined')),
      ],
    );
  }
}
