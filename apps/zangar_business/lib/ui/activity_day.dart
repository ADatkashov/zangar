import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/activity_intervals.dart';
import '../orders/models.dart';
import 'activity_summary.dart';
import 'activity_timeline.dart';
import 'strings.dart';

/// The selected day of ref 53: title, time axis and the three summary tiles.
class ActivityDay extends StatelessWidget {
  ActivityDay({super.key, required this.title, required this.window, required List<Order> orders, required this.onOpen})
    : occupying = orders.where((o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.declined).toList();
  final String title;
  final WorkDay? window;
  final List<Order> occupying;
  final ValueChanged<Order> onOpen;

  static int _minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final day = window;
    final range = day == null ? null : (_minutesOf(day.start), _minutesOf(day.end));
    final segments = daySegments(occupying, range);
    int? freeMinutes;
    int? loadPct;
    if (range != null && range.$2 > range.$1) {
      final (:busy, :known) = busyIntervals(occupying, range.$1, range.$2);
      if (known) {
        final busyMinutes = busy.fold<int>(0, (sum, i) => sum + (i.$2 - i.$1));
        freeMinutes = range.$2 - range.$1 - busyMinutes;
        loadPct = (busyMinutes * 100 / (range.$2 - range.$1)).round();
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZCard(
          key: const Key('activity-timeline'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                key: const Key('activity-timeline-title'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.xs),
              if (segments.isEmpty)
                Text(
                  s['employeeActivityEmptyDay'],
                  key: const Key('activity-empty-day'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                )
              else
                ActivityTimeline(segments: segments, onOpen: onOpen),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        ActivitySummary(orders: occupying.length, freeMinutes: freeMinutes, loadPct: loadPct),
      ],
    );
  }
}
