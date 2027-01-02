import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'period_page.dart';

/// Counts of a period and its popular services (BZ-V3-173).
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return PeriodPage(
      api: api,
      title: s['analytics'],
      builder: (context, stats, report, _) {
        if (stats.total == 0) return [SizedBox(height: 240, child: ZEmptyState(title: s['noData']))];
        final services = stats.services.values.toList()..sort((a, b) => b.bookings.compareTo(a.bookings));
        return [
          SalonStats([
            SalonStat(s['records'], '${stats.bookings}'),
            SalonStat(s['completedCount'], '${stats.completed}'),
            SalonStat(s['cancellations'], '${stats.cancelled}'),
            SalonStat(s['noShows'], '${stats.noShows}'),
            if (report != null) ...[
              SalonStat(s['uniqueClients'], '${report.uniqueClients}'),
              SalonStat(s['returningClients'], '${report.returningClients}'),
            ],
          ]),
          SalonStat(s['averageCheck'], money(stats.average)),
          if (services.isNotEmpty) ...[
            SalonSection(s['popular']),
            SalonDivided([
              for (final row in services.take(5))
                ZV31ListRow(title: row.name, subtitle: s.count('bookingWord', row.bookings), showChevron: false),
            ]),
          ],
        ];
      },
    );
  }
}
