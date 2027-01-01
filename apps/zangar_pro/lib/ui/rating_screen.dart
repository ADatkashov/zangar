import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'plural.dart';
import 'review_card.dart';
import 'review_summary.dart';
import 'strings.dart';
import 'v2.dart';

/// Ref 63 «Мой рейтинг»: the server rating, the per-star distribution and the
/// way back to the reviews. The distribution is counted from the loaded reviews
/// and drawn only when they are the complete published set (the endpoint caps at
/// 200). The mock's tabs, recommend share, trust label and rating history have
/// no Pro contract data and are absent.
class RatingScreen extends StatelessWidget {
  const RatingScreen({super.key, required this.me, required this.reviews});

  final ProMe me;
  final List<ProReview> reviews;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final published = reviews.where((r) => r.published).toList();
    final complete =
        published.isNotEmpty && published.length == me.publishedReviews;
    return Scaffold(
      appBar: AppBar(title: Text(s['ratingTitle'])),
      body: ListView(
        key: const Key('rating'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _hero(context),
          if (complete) ...[
            const SizedBox(height: ZSpace.md),
            _distribution(context, published),
          ],
          const SizedBox(height: ZSpace.md),
          _allReviews(context),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final average = averageText(me.ratingAvg!);
    const white = Colors.white;
    return V2Hero(
      colors: const [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)],
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZSpace.md,
          runSpacing: ZSpace.sm,
          children: [
            Semantics(
              label: s['a11yRating'].replaceAll('{n}', average),
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    average,
                    key: const Key('rating-average'),
                    style: TextStyle(
                      fontFamily: zV31FontFamily,
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      color: white,
                      height: 1.1,
                    ),
                  ),
                  starsRow(s, me.ratingAvg!.round(), size: 18),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['ratingMaster'],
                  style: t.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: white,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat_bubble_outline, size: 18, color: white),
                    const SizedBox(width: ZSpace.xs),
                    Text(
                      '${me.publishedReviews} ${s.plural('reviewsLower', me.publishedReviews)}',
                      style: t.bodyMedium?.copyWith(color: white),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _distribution(BuildContext context, List<ProReview> published) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return ZCard(
      key: const Key('rating-distribution'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s['ratingDistribution'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          for (var star = 5; star >= 1; star--)
            _bar(
              context,
              star,
              published.where((r) => r.rating == star).length,
              published.length,
            ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, int star, int count, int total) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    return Semantics(
      label: s['a11yRatingFilter']
          .replaceAll('{n}', '$star')
          .replaceAll('{count}', '$count'),
      excludeSemantics: true,
      child: Padding(
        key: Key('rating-bar-$star'),
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Text('$star', style: style),
            const SizedBox(width: 4),
            const Icon(Icons.star, size: 16, color: reviewStarColor),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: LinearProgressIndicator(
                value: count / total,
                minHeight: 10,
                borderRadius: BorderRadius.circular(999),
                color: z.primary,
                backgroundColor: z.skeleton,
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text(
                '$count (${(count * 100 / total).round()}%)',
                textAlign: TextAlign.end,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _allReviews(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return ZCard(
      key: const Key('rating-all-reviews'),
      onTap: () => Navigator.of(context).pop(),
      child: Row(
        children: [
          Icon(Icons.chat_bubble_outline, color: z.primary),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(
              s['allReviewsCount'].replaceAll('{n}', '${me.publishedReviews}'),
              style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Icon(Icons.chevron_right, color: z.muted),
        ],
      ),
    );
  }
}
