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
      periods: const [Period.today, Period.week, Period.month, Period.quarter, Period.custom],
      builder: (context, stats, report, reload) {
        final z = ZV31.of(context);
        final muted = ZV31Text.body.copyWith(color: z.inkMuted);
        Widget line(String label, String value) => Row(children: [
              Expanded(child: Text(label, style: muted)),
              Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ]);
        return [
          SalonStats([
            SalonStat(s['confirmedPayments'], money(report?.received ?? stats.paid),
                valueKey: const Key('paid-total'), note: s['byVisitDate']),
            SalonStat(s['awaitingCheck'], money(stats.toCheck), warn: stats.toCheck > 0),
            if (report != null) ...[
              SalonStat(s['worksSum'], money(report.completedValue), note: '${s['records']}: ${report.completedVisits}'),
              SalonStat(s['unpaid'], money(report.unpaidValue), note: '${s['records']}: ${report.unpaidVisits}'),
            ],
          ]),
          line(s['operations'], '${stats.paidCount}'),
          line(s['averageCheck'], money(stats.average)),
          for (final MapEntry(key: method, value: sum) in stats.byMethod.entries) line(s['m_$method'], money(sum)),
          Text(s['directNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          if (stats.paid > 0) PaymentBars(stats),
          SalonSection(
            s['operations'],
            link: s['analytics'],
            onLink: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AnalyticsScreen(api: api))),
          ),
          if (stats.payments.isEmpty)
            SizedBox(height: 160, child: ZEmptyState(title: s['noPayments']))
          else
            SalonDivided([
              for (final v in stats.payments)
                ZV31ListRow(
                  key: Key('payment-${v.id}'),
                  leading: const SalonIconTile(Icons.payments_outlined),
                  title: ['№${v.number}', if (v.paymentMethod != null) s['m_${v.paymentMethod}'].toLowerCase()].join(' · '),
                  subtitle: '${s['p_${v.paymentStatus}']} · ${MaterialLocalizations.of(context).formatShortMonthDay(v.start)}',
                  trailing: money(v.payable),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: api, id: v.id)));
                    await reload();
                  },
                ),
            ]),
        ];
      },
    );
  }
}
