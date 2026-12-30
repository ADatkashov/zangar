import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'analytics/analytics_charts.dart';
import 'localization/loc.dart';
import 'section_layout.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Captured payment statuses (money actually taken, refunds included).
bool isCaptured(ControlPayment p) =>
    p.status == 'succeeded' || p.status == 'partially_refunded' || p.status == 'refunded';

/// One calendar day of the loaded payments list.
class FinanceDay {
  FinanceDay(this.day);
  final DateTime day;
  int count = 0;
  int captured = 0;
  int refunded = 0;
}

/// Groups the loaded payments by local calendar day, newest first. Payments
/// without a timestamp are skipped (no invented dates).
List<FinanceDay> financeDays(List<ControlPayment> items) {
  final byDay = <DateTime, FinanceDay>{};
  for (final p in items) {
    final at = p.createdAt?.toLocal();
    if (at == null) continue;
    final key = DateTime(at.year, at.month, at.day);
    final d = byDay.putIfAbsent(key, () => FinanceDay(key));
    d.count++;
    if (isCaptured(p)) d.captured += p.amountTenge;
    d.refunded += p.refundedTenge;
  }
  return byDay.values.toList()..sort((a, b) => b.day.compareTo(a.day));
}

/// Finance reports tab (slot 066): ledger totals from the server plus a per-day
/// breakdown of the loaded payments. No arbitrary period, schedule or file export
/// exists in the API, so none is shown.
class FinanceReports extends StatefulWidget {
  const FinanceReports({super.key, required this.api, required this.items, this.direct = false});

  /// Direct mode: no commission and no partner accruals, so the ledger totals are not shown.
  final bool direct;
  final ControlOrdersApi api;
  final List<ControlPayment> items;

  @override
  State<FinanceReports> createState() => _FinanceReportsState();
}

class _FinanceReportsState extends State<FinanceReports> {
  late Future<Map<String, int>> _totals = readTotals(widget.api);

  /// The screen read the payments again, so the ledger totals are read again with them.
  @override
  void didUpdateWidget(FinanceReports old) {
    super.didUpdateWidget(old);
    if (identical(old.items, widget.items)) return;
    silently(() => readTotals(widget.api), (totals) {
      if (mounted) setState(() { _totals = SynchronousFuture(totals); });
    });
  }

  static String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final days = financeDays(widget.items);
    final shown = days.take(7).toList();
    final chart = days.take(14).toList().reversed.toList();
    final totalCount = days.fold<int>(0, (a, d) => a + d.count);
    final totalCaptured = days.fold<int>(0, (a, d) => a + d.captured);
    final totalRefunded = days.fold<int>(0, (a, d) => a + d.refunded);

    Widget cell(String text, int flex, {bool head = false, bool end = false, FontWeight? weight}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: end ? TextAlign.end : TextAlign.start,
        style: (head ? t.bodySmall?.copyWith(color: z.muted) : t.bodyMedium)?.copyWith(
          fontWeight: head ? FontWeight.w600 : weight,
        ),
      ),
    );

    return ListView(
      key: const Key('fin-reports'),
      padding: EdgeInsets.zero,
      children: [
        if (widget.direct)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Text(Loc.of(context)['pay.notice'], key: const Key('fin-rep-direct'), style: t.bodySmall?.copyWith(color: z.muted)),
          )
        else
        FutureBuilder<Map<String, int>>(
          future: _totals,
          builder: (context, snap) {
            final totals = snap.data ?? const <String, int>{};
            final loading = snap.connectionState != ConnectionState.done;
            String v(String k) => loading ? '…' : formatTenge(totals[k]);
            return KpiStrip(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
              children: [
                zKpiTile(context, 'kpi-rep-gmv', s['finRepGmv'], v('gmvTenge'), Icons.payments_outlined, anaViolet),
                zKpiTile(
                  context,
                  'kpi-rep-retained',
                  s['finRepRetained'],
                  v('retainedTenge'),
                  Icons.account_balance_wallet_outlined,
                  anaGreen,
                ),
                zKpiTile(
                  context,
                  'kpi-rep-commission',
                  s['finRepCommission'],
                  v('commissionTenge'),
                  Icons.percent_outlined,
                  anaViolet,
                ),
                zKpiTile(
                  context,
                  'kpi-rep-refunds',
                  s['finRepRefunds'],
                  v('refundsTenge'),
                  Icons.money_off_outlined,
                  anaAmber,
                ),
                zKpiTile(
                  context,
                  'kpi-rep-payable',
                  s['finRepPayable'],
                  v('payableTenge'),
                  Icons.account_balance_outlined,
                  anaGreen,
                ),
              ],
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (chart.isEmpty)
                SizedBox(
                  height: 240,
                  child: ZEmptyState(key: const Key('fin-reports-empty'), title: s['finEmpty']),
                )
              else ...[
                ZCard(
                  key: const Key('fin-rep-chart'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['finRepDynamics'], style: t.titleMedium),
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        '${s['anaPeak']}: ${formatTenge(chart.map((d) => d.captured).reduce((a, b) => a > b ? a : b))}',
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Semantics(
                        label: '${s['finRepDynamics']}: ${formatTenge(totalCaptured)}',
                        excludeSemantics: true,
                        child: SizedBox(
                          height: 120,
                          child: CustomPaint(
                            painter: AreaPainter([for (final d in chart) d.captured]),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                      const SizedBox(height: ZSpace.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(_day(chart.first.day), style: t.bodySmall, maxLines: 1)),
                          Flexible(child: Text(_day(chart.last.day), style: t.bodySmall, maxLines: 1)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ZSpace.md),
                ZCard(
                  key: const Key('fin-rep-daily'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(s['finRepDaily'], style: t.titleMedium),
                      const SizedBox(height: ZSpace.sm),
                      Row(
                        children: [
                          cell(s['finRepDate'], 14, head: true),
                          cell(s['finRepCount'], 10, head: true, end: true),
                          cell(s['finRepCaptured'], 20, head: true, end: true),
                          cell(s['payRefunded'], 18, head: true, end: true),
                        ],
                      ),
                      const Divider(height: ZSpace.md),
                      for (final d in shown)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              cell(_day(d.day), 14),
                              cell('${d.count}', 10, end: true),
                              cell(formatTenge(d.captured), 20, end: true, weight: FontWeight.w600),
                              cell(formatTenge(d.refunded), 18, end: true),
                            ],
                          ),
                        ),
                      const Divider(height: ZSpace.md),
                      Row(
                        key: const Key('fin-rep-total'),
                        children: [
                          cell(s['finRepTotal'], 14, weight: FontWeight.w800),
                          cell('$totalCount', 10, end: true, weight: FontWeight.w800),
                          cell(formatTenge(totalCaptured), 20, end: true, weight: FontWeight.w800),
                          cell(formatTenge(totalRefunded), 18, end: true, weight: FontWeight.w800),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: ZSpace.md),
              Text(
                widget.direct ? s['finListNote'] : s['finRepNote'],
                key: const Key('fin-rep-note'),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
