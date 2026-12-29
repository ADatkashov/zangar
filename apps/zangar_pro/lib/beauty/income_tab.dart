import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDayLong, monthLabel;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'visit_card.dart';
import 'week_chart.dart';
import 'workspaces.dart';

/// «Доход»: this month's visits the salon marked paid. It is what clients paid the salon, and is said so: the server
/// has no payout rules, so no reward or commission is shown.
class BeautyIncomeTab extends StatelessWidget {
  const BeautyIncomeTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  Widget build(BuildContext context) => BeautyLoad<List<Appointment>>(
    load: beauty.api.appointments,
    changes: beauty.changes,
    builder: (context, all, _) => _body(context, all),
  );

  Widget _body(BuildContext context, List<Appointment> all) {
    final s = BeautyStrings.of(context);
    final now = CityTime.now();
    final month = [
      for (final v in all.reversed)
        if (v.start.year == now.year && v.start.month == now.month) v,
    ];
    final paid = [
      for (final v in month)
        if (isPaid(v)) v,
    ];
    return BeautyList(
      children: [
        _hero(s, now, paidSum(paid)),
        BeautySection(s['finance']),
        BeautyMetricGrid([
          BeautyMetric(
            label: s['operations'],
            value: '${paid.length}',
            hint: s['operationsHint'],
            icon: Icons.account_balance_wallet_outlined,
          ),
          BeautyMetric(
            label: s['kpiDone'],
            value: '${month.where((v) => v.status == 'completed').length}',
            hint: monthLabel(s.lang, now),
            icon: Icons.check,
          ),
        ]),
        BeautySection(s['dynamics']),
        WeekChart(all),
        BeautySection(s['operationList']),
        if (paid.isEmpty) BeautyEmpty(s['operationsEmpty']),
        for (final v in paid)
          BeautyItem(
            key: Key('operation-${v.id}'),
            icon: Icons.receipt_long_outlined,
            title: v.fullTitle,
            subtitle: '${price(s, false, v.price)} · ${formatDayLong(s.lang, v.start)}',
            onTap: () => openVisit(context, beauty, v.id),
          ),
        const SizedBox(height: 4),
        BeautyNote(s['notReward']),
      ],
    );
  }

  Widget _hero(BeautyStrings s, DateTime now, int total) {
    final soft = TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .76));
    return BeautyHero(
      colors: ZHomeColors.light.bannerGradient,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s['paidHero'], style: soft),
            const SizedBox(height: 6),
            Text(
              price(s, false, total),
              key: const Key('income-total'),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text('${monthLabel(s.lang, now)} · ${s['paidHeroNote']}', style: soft),
          ],
        ),
      ),
    );
  }
}
