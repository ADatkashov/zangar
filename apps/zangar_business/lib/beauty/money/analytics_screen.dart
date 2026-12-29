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
    final t = Theme.of(context).textTheme;
    return PeriodPage(
      api: api,
      title: s['analytics'],
      periods: const [Period.week, Period.month, Period.quarter, Period.custom],
      builder: (context, stats, report, _) {
        if (stats.total == 0) return [SizedBox(height: 240, child: ZEmptyState(title: s['noData']))];
        final masters = stats.masters.values.toList()..sort((a, b) => b.paid.compareTo(a.paid));
        final services = stats.services.values.toList()..sort((a, b) => b.bookings.compareTo(a.bookings));
        Widget totals(String title, List<Total> rows, IconData? icon) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(title),
                const SizedBox(height: ZSpace.sm),
                BeautyRows(children: [
                  for (final row in rows)
                    BeautyRow(
                      icon: icon,
                      initial: icon == null ? row.name.characters.firstOrNull : null,
                      title: row.name,
                      subtitle: '${s['records']}: ${row.bookings}',
                      trailing: Text(money(row.paid), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                ]),
              ],
            );
        return [
          MetricRow([
            Metric(label: s['records'], value: '${stats.bookings}', icon: Icons.assignment_outlined),
            Metric(label: s['completedCount'], value: '${stats.completed}', icon: Icons.check),
          ]),
          MetricRow([
            Metric(label: s['averageCheck'], value: money(stats.average), icon: Icons.receipt_long_outlined),
            _Rating(api),
          ]),
          MetricRow([
            Metric(label: s['cancellations'], value: '${stats.percent(stats.cancelled)}%'),
            Metric(label: s['noShows'], value: '${stats.percent(stats.noShows)}%'),
          ]),
          if (report != null)
            MetricRow([
              Metric(label: s['uniqueClients'], value: '${report.uniqueClients}', icon: Icons.groups_outlined),
              Metric(label: s['returningClients'], value: '${report.returningClients}', icon: Icons.replay),
            ]),
          if (stats.paid > 0) ...[SectionTitle(s['trend']), PaymentBars(stats)],
          if (services.isNotEmpty) totals(s['popular'], services.take(5).toList(), Icons.content_cut),
          if (masters.isNotEmpty) totals(s['masters'], masters, null),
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
          return Metric(
            label: BeautyStrings.of(context)['rating'],
            value: reviews.isEmpty ? '—' : ReviewSummaries.average(reviews).toStringAsFixed(1),
            icon: Icons.star_outline,
          );
        },
      );
}
