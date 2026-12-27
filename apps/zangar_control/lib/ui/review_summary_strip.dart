import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/reviews_api.dart';
import 'strings.dart';

/// Rating summary of the reviews section (slot 076, ref-090 KPI row): average, total and the positive / neutral /
/// negative split from `GET /api/v1/control/reviews/summary`. Wide screens show five cards in a row; phones show one
/// compact card with the same numbers plus a proportional sentiment bar (the only distribution the contract has —
/// there is no per-star breakdown, period delta or trend, so none is drawn).
class ReviewSummaryStrip extends StatelessWidget {
  const ReviewSummaryStrip({
    super.key,
    required this.summary,
    required this.wide,
  });

  final ReviewSummary summary;
  final bool wide;

  @override
  Widget build(BuildContext context) =>
      wide ? _wide(context) : _compact(context);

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

  Widget _compact(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final total = summary.positive + summary.neutral + summary.negative;
    Widget count(String key, int value, IconData icon, Color color) => Expanded(
      child: Semantics(
        label: '${s[key]}: $value',
        excludeSemantics: true,
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            Text('$value', style: t.titleMedium),
            Text(
              s[key],
              style: t.bodySmall?.copyWith(color: z.muted),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
    return ZCard(
      key: const Key('rv-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.star, color: Colors.amber),
              const SizedBox(width: ZSpace.xs),
              Text(
                summary.average?.toStringAsFixed(1) ?? '—',
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  '${s['rvTotal']} · ${summary.total}',
                  style: t.bodyMedium?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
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
                        (summary.positive, Colors.green),
                        (summary.neutral, Colors.orange),
                        (summary.negative, z.danger),
                      ])
                        if (n > 0)
                          Expanded(
                            flex: n,
                            child: ColoredBox(color: color),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              count(
                'rvPositive',
                summary.positive,
                Icons.sentiment_satisfied_alt,
                Colors.green,
              ),
              count(
                'rvNeutral',
                summary.neutral,
                Icons.sentiment_neutral,
                Colors.orange,
              ),
              count(
                'rvNegative',
                summary.negative,
                Icons.sentiment_dissatisfied,
                z.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
