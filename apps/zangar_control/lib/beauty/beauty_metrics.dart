import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import 'beauty_kit.dart';

/// V2 metric card of the direction.
class BeautyMetric extends StatelessWidget {
  const BeautyMetric(this.id, this.label, this.value, this.icon, this.note, {super.key});
  final String id;
  final String label;
  final String value;
  final IconData icon;
  final String note;

  @override
  Widget build(BuildContext context) => ZCard(
        key: Key('beauty-kpi-$id'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle(context))),
                Icon(icon, size: 16, color: ZangarColors.of(context).primary),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            Text(value, maxLines: 1, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle(context)),
          ],
        ),
      );
}

/// Four in a row on desktop, two by two on phones.
class BeautyMetrics extends StatelessWidget {
  const BeautyMetrics({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, bounds) {
          final columns = bounds.maxWidth >= 640 ? 4 : 2;
          final width = (bounds.maxWidth - ZSpace.sm * (columns - 1)) / columns;
          return Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [for (final child in children) SizedBox(width: width, child: child)],
          );
        },
      );
}

/// Visits per day as the V2 bars: the busiest day is solid. Day numbers thin out when there are many.
class BeautyDayBars extends StatelessWidget {
  const BeautyDayBars({super.key, required this.days});
  final List<BeautyDayFigures> days;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final peak = days.fold(0, (m, d) => d.appointments > m ? d.appointments : m);
    final every = (days.length / 10).ceil();
    return ZCard(
      key: const Key('beauty-day-bars'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(groupAmount(days.fold(0, (n, d) => n + d.appointments)),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, day) in days.indexed)
                  Expanded(
                    child: Semantics(
                      label: '${day.date.day}.${day.date.month}: ${day.appointments}',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              height: peak == 0 ? 2 : 2 + 88 * day.appointments / peak,
                              decoration: BoxDecoration(
                                color: day.appointments == peak && peak > 0 ? z.primary : z.primary.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(ZSpace.xs),
                              ),
                            ),
                            const SizedBox(height: ZSpace.xs),
                            SizedBox(
                              height: 16,
                              child: i % every == 0
                                  ? Text('${day.date.day}', softWrap: false, overflow: TextOverflow.visible, style: mutedStyle(context))
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
