import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../shell/ref_card.dart';
import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'money_model.dart';
import 'period_page.dart';

/// Counts and confirmed money of a period. Specialist load needs their schedules, which the service does not keep,
/// so it is not shown.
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
      builder: (context, stats, _) {
        if (stats.total == 0) return [SizedBox(height: 240, child: ZEmptyState(title: s['noData']))];
        final masters = stats.masters.values.toList()..sort((a, b) => b.paid.compareTo(a.paid));
        return [
          StatRow([
            StatTile('${stats.bookings}', s['records']),
            StatTile('${stats.percent(stats.cancelled)}%', s['cancellations']),
            StatTile('${stats.percent(stats.noShows)}%', s['noShows']),
          ]),
          _Bars(stats),
          if (masters.isNotEmpty) Text(s['masters'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (masters.isNotEmpty)
            BeautyRows(children: [
              for (final m in masters)
                BeautyRow(
                  initial: m.name.characters.firstOrNull,
                  title: m.name,
                  subtitle: '${m.bookings} ${s['bookingsCount']}',
                  trailing: Text(money(m.paid), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
            ]),
        ];
      },
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.stats);
  final MoneyStats stats;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final buckets = stats.buckets();
    final top = buckets.fold(0, (m, b) => b.$3 > m ? b.$3 : m);
    final monthly = stats.range.duration.inDays > 62;
    String label(DateTime from, DateTime to) => monthly ? '${from.month}.${from.year % 100}' : '${from.day}–${to.day}';
    return RefCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s[monthly ? 'byMonths' : 'byWeeks'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: ZSpace.sm),
        SizedBox(
          height: 130,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (from, to, sum) in buckets)
              Expanded(
                child: Semantics(
                  label: '${label(from, to)}: ${money(sum)}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(_short(sum), style: t.labelSmall)),
                      Container(
                        height: top == 0 ? 2 : 2 + 90 * sum / top,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                        ),
                      ),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(label(from, to), style: t.labelSmall)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  static String _short(int tenge) => tenge >= 1000 ? '${(tenge / 1000).round()}k' : '$tenge';
}
