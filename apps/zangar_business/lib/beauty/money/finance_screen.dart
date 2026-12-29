import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_screen.dart';
import 'analytics_screen.dart';
import 'bars.dart';
import 'money_model.dart';
import 'period_page.dart';
import '../../ui/biz_hero.dart';

/// Direct payments of the salon's visits in a period. Totals are computed from the bookings themselves.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return PeriodPage(
      api: api,
      title: s['finance'],
      periods: const [Period.today, Period.week, Period.month, Period.custom],
      builder: (context, stats, report, reload) => [
        BizHero(gradient: moneyHeroGradient, children: [
          Text(s['confirmedPayments'], style: TextStyle(color: Colors.white.withValues(alpha: .75))),
          Text(money(report?.received ?? stats.paid), key: const Key('paid-total'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          Text(s['directPayment'], style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .75))),
        ]),
        SectionTitle(s['overview']),
        MetricRow([
          Metric(label: s['operations'], value: '${stats.paidCount}', note: s['opsConfirmed'], icon: Icons.receipt_long_outlined),
          Metric(label: s['awaitingCheck'], value: money(stats.toCheck), icon: Icons.schedule),
        ]),
        Metric(label: s['averageCheck'], value: money(stats.average), icon: Icons.sell_outlined),
        if (report != null)
          MetricRow([
            Metric(label: s['completedValue'], value: money(report.completedValue), note: '${s['records']}: ${report.completedVisits}'),
            Metric(label: s['unpaid'], value: money(report.unpaidValue), note: '${s['records']}: ${report.unpaidVisits}'),
          ]),
        if (stats.byMethod.isNotEmpty)
          BeautyCard(
            child: Column(children: [
              for (final MapEntry(key: method, value: sum) in stats.byMethod.entries)
                Row(children: [Expanded(child: Text(s['m_$method'])), Text(money(sum), style: Theme.of(context).textTheme.titleSmall)]),
            ]),
          ),
        if (stats.paid > 0) ...[SectionTitle(s['trend']), PaymentBars(stats)],
        SectionTitle(
          s['operations'],
          link: s['analytics'],
          onLink: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AnalyticsScreen(api: api))),
        ),
        if (stats.payments.isEmpty)
          SizedBox(height: 200, child: ZEmptyState(title: s['noPayments']))
        else
          BeautyRows(children: [
            for (final v in stats.payments)
              BeautyRow(
                key: Key('payment-${v.id}'),
                icon: Icons.payments_outlined,
                title: v.fullTitle,
                subtitle: [
                  money(v.price),
                  if (v.paymentMethod != null) s['m_${v.paymentMethod}'],
                  MaterialLocalizations.of(context).formatShortMonthDay(v.start),
                ].join(' · '),
                trailing: BeautyChip(s['p_${v.paymentStatus}'], statusColors(context, v.paymentStatus)),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: v.id)));
                  await reload();
                },
              ),
          ]),
        BeautyNote(s['directNote']),
      ],
    );
  }
}
