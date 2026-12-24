import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../amount_format.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'analytics_charts.dart';

/// Finance tab (slot 094): ledger totals (all settled payments) and payment statuses of the loaded list.
class AnalyticsFinanceTab extends StatelessWidget {
  const AnalyticsFinanceTab({super.key, required this.sample});
  final AnalyticsSample sample;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final totals = sample.totals;
    final byStatus = <String, int>{};
    for (final p in sample.payments) {
      byStatus[p.status] = (byStatus[p.status] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            anaKpi(
              context,
              'kpi-ana-fin-paid',
              s['anaPaymentsOk'],
              formatTenge(sample.retainedTenge),
              Icons.payments_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-fin-commission',
              s['anaFinCommission'],
              formatTenge(totals['commissionTenge']),
              Icons.percent_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-fin-refunded',
              s['anaFinRefunded'],
              formatTenge(sample.refundsTenge),
              Icons.money_off_outlined,
              anaAmber,
            ),
            anaKpi(
              context,
              'kpi-ana-fin-net',
              s['anaFinPayoutsNet'],
              formatTenge(totals['payableTenge']),
              Icons.account_balance_wallet_outlined,
              anaGreen,
            ),
          ],
        ),
        if (sample.ledgerIncomplete) ...[
          const SizedBox(height: ZSpace.sm),
          Text(s['anaNoteLedgerGap'], key: const Key('ana-ledger-gap'), style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-by-pay-status'),
          title: s['anaByPayStatus'],
          rows: anaTop(byStatus, 8),
          label: (status) => paymentStatusLabel(s, status),
          total: sample.payments.length,
          emptyText: s['dashNoOrders'],
        ),
      ],
    );
  }
}
