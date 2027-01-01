import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'review_summary.dart';
import 'strings.dart';

/// «Мой рейтинг»: the server rating, the per-star distribution and the way back to the reviews. V3.1 has no frame for
/// it, so it keeps its content in the look of the reviews frame. The distribution is counted from the loaded reviews
/// and drawn only when they are the complete published set (the endpoint caps at 200).
class RatingScreen extends StatelessWidget {
  const RatingScreen({super.key, required this.me, required this.reviews});

  final ProMe me;
  final List<ProReview> reviews;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final published = reviews.where((r) => r.published).toList();
    final complete = published.isNotEmpty && published.length == me.publishedReviews;
    return Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: s['ratingTitle'],
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              key: const Key('rating'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                ReviewSummaryCard(me: me, averageKey: const Key('rating-average')),
                if (complete) ...[
                  const SizedBox(height: 20),
                  Column(
                    key: const Key('rating-distribution'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(s['ratingDistribution'], style: ZV31Text.section.copyWith(color: z.ink)),
                      ),
                      const SizedBox(height: 8),
                      for (var star = 5; star >= 1; star--)
                        _bar(context, star, published.where((r) => r.rating == star).length, published.length),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                ZV31ListRow(
                  key: const Key('rating-all-reviews'),
                  title: s['allReviewsCount'].replaceAll('{n}', '${me.publishedReviews}'),
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, int star, int count, int total) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final style = ZV31Text.caption.copyWith(color: z.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      label: s['a11yRatingFilter'].replaceAll('{n}', '$star').replaceAll('{count}', '$count'),
      excludeSemantics: true,
      child: Padding(
        key: Key('rating-bar-$star'),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text('$star', style: style),
            const SizedBox(width: 4),
            ZV31Icon(ZV31Glyph.star, size: 14, color: z.ink),
            const SizedBox(width: 12),
            Expanded(
              child: LinearProgressIndicator(
                value: count / total,
                minHeight: 8,
                borderRadius: BorderRadius.circular(z.radiusFull),
                color: z.primary,
                backgroundColor: z.primarySoft,
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text('$count (${(count * 100 / total).round()}%)', textAlign: TextAlign.end, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
