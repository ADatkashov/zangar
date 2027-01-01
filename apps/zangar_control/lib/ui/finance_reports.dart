import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'finance_v31.dart';
import 'table/table_kit.dart' show wideTable;
import 'localization/loc.dart';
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
  const FinanceReports({
    super.key,
    required this.api,
    required this.items,
    this.direct = false,
    this.actions = const [],
  });

  /// Export and refresh, on a wide window.
  final List<Widget> actions;

  /// Direct mode: turnover and refunds are those of the loaded payments; payable is the ledger's.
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
      if (mounted) {
        setState(() {
          _totals = SynchronousFuture(totals);
        });
      }
    });
  }

  static String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

  static String _thousands(int tenge) => tenge % 1000 == 0 ? '${tenge ~/ 1000}' : (tenge / 1000).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final days = financeDays(widget.items);
    final shown = days.take(7).toList();
    final chart = days.take(14).toList().reversed.toList();
    final totalCount = days.fold<int>(0, (a, d) => a + d.count);
    final totalCaptured = days.fold<int>(0, (a, d) => a + d.captured);
    final totalRefunded = days.fold<int>(0, (a, d) => a + d.refunded);
    final commission = widget.items.where(isCaptured).fold<int>(0, (a, p) => a + p.commissionTenge);
    final gutter = v31Gutter(context);

    // One child, so the table and its note exist below a tall header.
    return ListView(
      key: const Key('fin-reports'),
      padding: EdgeInsets.all(gutter),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.direct) ...[
              KeyedSubtree(
                key: const Key('fin-rep-direct'),
                child: V31Banner(title: l['pay.v31.bannerTitle'], body: l['pay.v31.bannerBody']),
              ),
              const SizedBox(height: 16),
            ],
            if (widget.actions.isNotEmpty) ...[
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: widget.actions,
              ),
              const SizedBox(height: 16),
            ],
            FutureBuilder<Map<String, int>>(
              future: _totals,
              builder: (context, snap) {
                final totals = snap.data ?? const <String, int>{};
                final loading = snap.connectionState != ConnectionState.done;
                String v(String k) => loading ? '…' : formatTenge(totals[k]);
                final direct = widget.direct;
                return V31KpiRow(
                  children: [
                    V31Kpi(
                      key: const Key('kpi-rep-gmv'),
                      label: l['pay.v31.turnover'],
                      value: direct ? formatTenge(totalCaptured) : v('gmvTenge'),
                    ),
                    V31Kpi(
                      key: const Key('kpi-rep-retained'),
                      label: l['pay.v31.afterRefunds'],
                      value: direct ? formatTenge(totalCaptured - totalRefunded) : v('retainedTenge'),
                    ),
                    V31Kpi(
                      key: const Key('kpi-rep-refunds'),
                      label: s['finRepRefunds'],
                      value: direct ? formatTenge(totalRefunded) : v('refundsTenge'),
                    ),
                    V31Kpi(
                      key: const Key('kpi-rep-commission'),
                      label: s['finRepCommission'],
                      value: direct ? formatTenge(commission) : v('commissionTenge'),
                    ),
                    V31Kpi(key: const Key('kpi-rep-payable'), label: s['finRepPayable'], value: v('payableTenge')),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            if (chart.isEmpty)
              SizedBox(
                height: 240,
                child: ZV31State.empty(key: const Key('fin-reports-empty'), title: s['finEmpty']),
              )
            else ...[
              V31Card(
                key: const Key('fin-rep-chart'),
                title: s['finRepDynamics'],
                child: V31DayBars(
                  semantics: '${s['finRepDynamics']}: ${formatTenge(totalCaptured)}',
                  values: [for (final d in chart) d.captured],
                  valueLabels: [for (final d in chart) _thousands(d.captured)],
                  dayLabels: [for (final d in chart) chart.length > 7 ? '${d.day.day}' : _day(d.day)],
                  barWidth: 28,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                key: const Key('fin-rep-daily'),
                builder: (context, c) {
                  final rows = [for (final d in shown) (_day(d.day), d.count, d.captured, d.refunded)];
                  final total = (l['pay.v31.total'], totalCount, totalCaptured, totalRefunded);
                  if (!wideTable(context, c.maxWidth)) {
                    return Column(
                      children: [
                        for (final r in [...rows, total])
                          V31ListCard(
                            key: r.$1 == total.$1 ? const Key('fin-rep-total') : null,
                            title: r.$1,
                            trailing: formatTenge(r.$3),
                            lines: ['${s['finRepCount']}: ${r.$2}', '${s['payRefunded']}: ${formatTenge(r.$4)}'],
                          ),
                      ],
                    );
                  }
                  Widget strong(String text) => V31Cell(text, strong: true);
                  return V31Table(
                    columns: [
                      V31Column(s['finRepDate'], flex: 2),
                      V31Column(s['finRepCount'], width: 100),
                      V31Column(s['finRepCaptured'], width: 170, end: true),
                      V31Column(s['payRefunded'], width: 170, end: true),
                      V31Column(l['pay.v31.total'], width: 170, end: true),
                    ],
                    rows: [
                      for (final r in rows)
                        V31Row(
                          cells: [
                            V31Cell(r.$1),
                            V31Cell('${r.$2}'),
                            V31Cell(formatTenge(r.$3)),
                            V31Cell(formatTenge(r.$4)),
                            V31Cell(formatTenge(r.$3 - r.$4)),
                          ],
                        ),
                      V31Row(
                        cells: [
                          KeyedSubtree(key: const Key('fin-rep-total'), child: strong(total.$1)),
                          strong('${total.$2}'),
                          strong(formatTenge(total.$3)),
                          strong(formatTenge(total.$4)),
                          strong(formatTenge(total.$3 - total.$4)),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
            V31Note(
              key: const Key('fin-rep-note'),
              widget.direct
                  ? '${s['finListNote']} ${l['pay.v31.chartNote']}. ${l['pay.v31.zeroNote']}'
                  : '${s['finRepNote']} ${l['pay.v31.chartNote']}.',
            ),
          ],
        ),
      ],
    );
  }
}
