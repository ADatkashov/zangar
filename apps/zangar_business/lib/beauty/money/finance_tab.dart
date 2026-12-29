import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../shell/ref_card.dart';
import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_screen.dart';
import 'analytics_screen.dart';
import 'money_model.dart';
import 'period_page.dart';

/// Direct payments of the salon's visits in a period. Totals are computed from the bookings themselves.
class FinanceTab extends StatelessWidget {
  const FinanceTab({super.key, required this.api, this.actions});
  final BeautyApi api;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return PeriodPage(
      api: api,
      title: s['navFinance'],
      actions: actions,
      periods: const [Period.today, Period.week, Period.month, Period.custom],
      builder: (context, stats, reload) => [
        RefCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['confirmedPayments'], style: t.bodySmall?.copyWith(color: muted)),
            Text(money(stats.paid), key: const Key('paid-total'), style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text(s['directPayment'], style: t.bodySmall?.copyWith(color: muted)),
          ]),
        ),
        StatRow([
          StatTile(money(stats.toCheck), s['awaitingCheck']),
          StatTile(money(stats.average), s['averageCheck']),
        ]),
        if (stats.byMethod.isNotEmpty)
          RefCard(
            child: Column(children: [
              for (final MapEntry(key: method, value: sum) in stats.byMethod.entries)
                Row(children: [Expanded(child: Text(s['m_$method'])), Text(money(sum), style: t.titleSmall)]),
            ]),
          ),
        Row(children: [
          Expanded(child: Text(s['operations'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          TextButton(
            key: const Key('open-analytics'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AnalyticsScreen(api: api))),
            child: Text('${s['analytics']} →'),
          ),
        ]),
        if (stats.payments.isEmpty)
          SizedBox(height: 200, child: ZEmptyState(title: s['noPayments']))
        else
          BeautyRows(children: [
            for (final v in stats.payments)
              BeautyRow(
                key: Key('payment-${v.id}'),
                icon: Icons.payments_outlined,
                title: '${v.number} · ${money(v.price)}',
                subtitle:
                    '${v.paymentMethod == null ? '' : '${s['m_${v.paymentMethod}']} · '}${MaterialLocalizations.of(context).formatShortMonthDay(v.start)}',
                trailing: BeautyChip(s['p_${v.paymentStatus}'], statusColors(context, v.paymentStatus)),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: v.id)));
                  await reload();
                },
              ),
          ]),
      ],
    );
  }
}
