import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/reviews_api.dart';
import 'strings.dart';
import 'v2_list.dart';

/// Rating summary of the reviews section (slot 076, ref-090 KPI row): average, total and the positive / neutral /
/// negative split from `GET /api/v1/control/reviews/summary`. Wide screens show five cards in a row; phones show one
/// compact card with the same numbers plus a proportional sentiment bar (the only distribution the contract has —
/// there is no per-star breakdown, period delta or trend, so none is drawn).
class ReviewSummaryStrip extends StatelessWidget {
  const ReviewSummaryStrip({super.key, required this.summary, this.wide = false});

  final ReviewSummary summary;

  /// The desktop queue keeps its row of five cards above the table.
  final bool wide;

  @override
  Widget build(BuildContext context) => wide ? _wide(context) : _hero(context);

  Widget _wide(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Row(
      key: const Key('rv-summary'),
      children: [
        for (final (key, value, icon, color) in [
          (
            'rvAvg',
            summary.average?.toStringAsFixed(1) ?? '—',
            Icons.star,
            Colors.amber,
          ),
          ('rvTotal', '${summary.total}', Icons.people_outline, z.primary),
          (
            'rvPositive',
            '${summary.positive}',
            Icons.sentiment_satisfied_alt,
            Colors.green,
          ),
          (
            'rvNeutral',
            '${summary.neutral}',
            Icons.sentiment_neutral,
            Colors.orange,
          ),
          (
            'rvNegative',
            '${summary.negative}',
            Icons.sentiment_dissatisfied,
            z.danger,
          ),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: ZSpace.sm),
              child: ZCard(
                child: Row(
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(value, style: t.titleLarge),
                          Text(s[key], style: t.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final on = Theme.of(context).colorScheme.onPrimary;
    final average = summary.average;
    final total = summary.positive + summary.neutral + summary.negative;
    Widget count(String key, int value, IconData icon) => Expanded(
      child: Semantics(
        label: '${s[key]}: $value',
        excludeSemantics: true,
        child: Column(
          children: [
            Icon(icon, size: 18, color: on),
            Text('$value', style: t.titleMedium?.copyWith(color: on)),
            Text(s[key], style: t.bodySmall?.copyWith(color: on), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
    // Control Design V2: the average heads the screen; the split of the same reviews stays under it.
    return V2Hero(
      key: const Key('rv-summary'),
      label: s['rvAvg'],
      value: average == null ? '—' : '${average.toStringAsFixed(1)} / 5',
      note: '${s['rvTotal']} · ${summary.total}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (average != null)
            ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(average >= i - 0.25 ? Icons.star : (average >= i - 0.75 ? Icons.star_half : Icons.star_border), size: 18, color: on),
                ],
              ),
            ),
          if (total > 0) ...[
            const SizedBox(height: ZSpace.sm),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    key: const Key('rv-summary-bar'),
                    children: [
                      for (final (n, color) in [
                        (summary.positive, Colors.lightGreenAccent),
                        (summary.neutral, Colors.amber),
                        (summary.negative, Colors.redAccent),
                      ])
                        if (n > 0) Expanded(flex: n, child: ColoredBox(color: color)),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: ZSpace.xs),
          Row(
            children: [
              count('rvPositive', summary.positive, Icons.sentiment_satisfied_alt),
              count('rvNeutral', summary.neutral, Icons.sentiment_neutral),
              count('rvNegative', summary.negative, Icons.sentiment_dissatisfied),
            ],
          ),
        ],
      ),
    );
  }
}
