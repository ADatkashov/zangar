import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_screen.dart';
import 'bars.dart';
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
      builder: (context, stats, report, reload) {
        final z = ZV31.of(context);
        return [
          SalonStats([
            SalonStat(s['opsConfirmed'], money(report?.received ?? stats.paid),
                valueKey: const Key('paid-total'), note: s['byVisitDate']),
            SalonStat(s['awaitingCheck'], money(stats.toCheck), warn: stats.toCheck > 0),
            if (report != null) ...[
              SalonStat(s['worksSum'], money(report.completedValue)),
              SalonStat(s['unpaid'], money(report.unpaidValue)),
            ],
          ]),
          // Owner decision 2027-01-02: no commission at launch.
          ZV31SummaryLine(key: const Key('commission'), label: s['commission'], value: '0%'),
          Text(s['directNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          if (stats.paid > 0) PaymentBars(stats),
          SalonSection(s['operations']),
          if (stats.payments.isEmpty)
            SizedBox(height: 160, child: ZEmptyState(title: s['noPayments']))
          else
            SalonDivided([
              for (final v in stats.payments)
                ZV31ListRow(
                  key: Key('payment-${v.id}'),
                  icon: ZV31Glyph.money,
                  title: ['№${v.number}', if (v.paymentMethod != null) s['m_${v.paymentMethod}'].toLowerCase()].join(' · '),
                  subtitle: s['p_${v.paymentStatus}'],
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
