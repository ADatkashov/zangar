import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../finance_display.dart';
import '../strings.dart';
import 'analytics_charts.dart';

/// Finance tab (slot 094): ledger totals (all settled payments) and payment statuses of the loaded list.
class AnalyticsFinanceTab extends StatelessWidget {
  const AnalyticsFinanceTab({super.key, required this.sample, this.direct = false});
  final AnalyticsSample sample;

  /// Direct mode: no commission and no partner accruals.
  final bool direct;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final byStatus = <String, int>{};
    for (final p in sample.payments) {
      byStatus[p.status] = (byStatus[p.status] ?? 0) + 1;
    }
    final captured = [for (final p in sample.payments) if (const {'succeeded', 'partially_refunded', 'refunded'}.contains(p.status)) p.amountTenge];
    final average = captured.isEmpty ? null : (captured.reduce((a, b) => a + b) / captured.length).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        anaStrip(context, [
            anaKpi(context, 'kpi-ana-fin-gmv', s['anaFinGmv'], formatTenge(sample.gmvTenge), Icons.sync_alt, anaViolet),
            anaKpi(
              context,
              'kpi-ana-fin-paid',
              direct ? Loc.of(context)['pay.kpi.confirmed'] : s['anaPaymentsOk'],
              formatTenge(sample.retainedTenge),
              Icons.payments_outlined,
              anaViolet,
            ),
            anaKpi(context, 'kpi-ana-fin-refunded', s['anaFinRefunded'], formatTenge(sample.refundsTenge), Icons.money_off_outlined, anaAmber),
            anaKpi(context, 'kpi-ana-fin-average', s['anaFinAverage'], formatTenge(average), Icons.receipt_outlined, anaGreen),
        ]),
        if (direct) ...[
          const SizedBox(height: ZSpace.sm),
          Text(Loc.of(context)['pay.notice'], key: const Key('ana-direct-note'), style: Theme.of(context).textTheme.bodySmall),
        ] else if (sample.ledgerIncomplete) ...[
          const SizedBox(height: ZSpace.sm),
          Text(s['anaNoteLedgerGap'], key: const Key('ana-ledger-gap'), style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: ZSpace.md),
        anaPair(
          AnaGroupCard(
          key: const Key('ana-by-pay-status'),
          title: s['anaByPayStatus'],
          rows: anaTop(byStatus, 8),
          label: (status) => directAwareStatus(Loc.of(context), status, mode: direct ? 'direct' : null),
          emptyText: s['dashNoOrders'],
        ),
          const SizedBox.shrink(),
        ),
        const SizedBox(height: ZSpace.sm),
        Text(s['anaFinNote'], key: const Key('ana-fin-note'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ],
    );
  }
}
