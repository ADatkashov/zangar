import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart' show weekdayShort;

/// Seven bars, Monday to Sunday, under their total; the best day is solid. Used by the income screens of both domains.
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.sums, required this.total, required this.lang, required this.label});

  /// One amount per weekday, Monday first.
  final List<int> sums;

  /// The formatted total of [sums].
  final String total;
  final String lang;

  /// What the chart shows, for screen readers.
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final top = math.max(1, sums.reduce(math.max));
    return Semantics(
      label: '$label: $total',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            total,
            key: const Key('week-total'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: z.ink),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [for (var i = 0; i < 7; i++) Expanded(child: _bar(z, i, top))],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(ZangarColors z, int day, int top) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      children: [
        Container(
          height: 3 + 70 * sums[day] / top,
          decoration: BoxDecoration(
            color: sums[day] == top ? z.primary : z.primary.withValues(alpha: .28),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          weekdayShort(lang, day + 1),
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: 10, color: z.muted),
        ),
      ],
    ),
  );
}
