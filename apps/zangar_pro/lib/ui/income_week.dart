import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart' show weekdayShort;

/// The V3.1 income chart: seven days ending on [last], which is the highlighted bar.
class IncomeWeek extends StatelessWidget {
  const IncomeWeek({super.key, required this.sums, required this.last, required this.lang, required this.label});

  /// One amount per day, the oldest first.
  final List<int> sums;
  final DateTime last;
  final String lang;

  /// What the chart shows and its total, for screen readers.
  final String label;

  static const _track = 80.0;

  @override
  Widget build(BuildContext context) {
    final top = math.max(1, sums.reduce(math.max));
    return Semantics(
      key: const Key('income-week'),
      label: label,
      excludeSemantics: true,
      child: Row(children: [for (var i = 0; i < sums.length; i++) Expanded(child: _bar(context, i, top))]),
    );
  }

  Widget _bar(BuildContext context, int i, int top) {
    final z = ZV31.of(context);
    final day = DateTime(last.year, last.month, last.day - (sums.length - 1 - i));
    return Column(
      children: [
        SizedBox(
          height: _track,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 24,
              height: math.max(4, _track * sums[i] / top),
              decoration: BoxDecoration(
                color: i == sums.length - 1 ? z.primary : z.primarySoft,
                borderRadius: BorderRadius.circular(z.radiusTag),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          weekdayShort(lang, day.weekday),
          textScaler: TextScaler.noScaling,
          style: ZV31Text.micro.copyWith(color: z.inkMuted),
        ),
      ],
    );
  }
}
