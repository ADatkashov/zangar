import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../reviews_screen.dart';
import 'bars.dart';
import 'money_model.dart';
import 'period_page.dart';

/// Counts and confirmed money of a period. Specialist load needs their schedules, which the service does not keep,
/// so it is not shown. The rating covers all published reviews, whatever the period.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return PeriodPage(
      api: api,
      title: s['analytics'],
      periods: const [Period.week, Period.month, Period.quarter, Period.custom],
      builder: (context, stats, report, _) {
        if (stats.total == 0) return [SizedBox(height: 240, child: ZEmptyState(title: s['noData']))];
        final z = ZV31.of(context);
        final masters = stats.masters.values.toList()..sort((a, b) => b.paid.compareTo(a.paid));
        final services = stats.services.values.toList()..sort((a, b) => b.bookings.compareTo(a.bookings));
        Widget totals(String title, List<Total> rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SalonSection(title),
              SalonDivided([
                for (final row in rows)
                  ZV31ListRow(
                    title: row.name,
                    subtitle: '${s['records']}: ${row.bookings}',
                    trailing: money(row.paid),
                    showChevron: false,
                  ),
              ]),
            ]);
        return [
          SalonStats([
            SalonStat(s['records'], '${stats.bookings}'),
            SalonStat(s['completedCount'], '${stats.completed}'),
            SalonStat(s['cancellations'], '${stats.cancelled}', note: '${stats.percent(stats.cancelled)}%'),
            SalonStat(s['noShows'], '${stats.noShows}', note: '${stats.percent(stats.noShows)}%'),
            if (report != null) ...[
              SalonStat(s['uniqueClients'], '${report.uniqueClients}'),
              SalonStat(s['returningClients'], '${report.returningClients}'),
            ],
            SalonStat(s['averageCheck'], money(stats.average)),
            _Rating(api),
          ]),
          if (stats.paid > 0) PaymentBars(stats),
          if (services.isNotEmpty) totals(s['popular'], services.take(5).toList()),
          if (masters.isNotEmpty) totals(s['masters'], masters),
          Text(s['directNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ];
      },
    );
  }
}

/// A dash until there is a complete set of published reviews to average.
class _Rating extends StatelessWidget {
  const _Rating(this.api);
  final BeautyApi api;

  @override
  Widget build(BuildContext context) => FutureBuilder<ReviewSummaries>(
        future: ReviewSummaries.load(api),
        builder: (context, snapshot) {
          final reviews = snapshot.data?.reviews ?? const <SalonReview>[];
          final s = BeautyStrings.of(context);
          final average = reviews.isEmpty ? '—' : ReviewSummaries.average(reviews).toStringAsFixed(1);
          return SalonStat(s['rating'], s.lang == 'en' ? average : average.replaceAll('.', ','));
        },
      );
}
