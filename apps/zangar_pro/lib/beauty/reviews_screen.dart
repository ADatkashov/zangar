import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_palette.dart';
import '../ui/strings.dart' show formatDayLong;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// Average of the published ratings with one decimal, with the locale's decimal sign.
String average(String lang, List<SalonReview> published) {
  final value = (published.fold(0, (sum, r) => sum + r.rating) / published.length).toStringAsFixed(1);
  return lang == 'en' ? value : value.replaceAll('.', ',');
}

/// Reviews of this specialist's visits. The server exposes no client identity and no reply.
class BeautyReviewsScreen extends StatelessWidget {
  const BeautyReviewsScreen({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  Widget build(BuildContext context) => BeautyPage(
    title: BeautyStrings.of(context)['reviews'],
    body: BeautyLoad<List<SalonReview>>(
      load: beauty.api.reviews,
      changes: beauty.changes,
      builder: (context, reviews, _) {
        final s = BeautyStrings.of(context);
        final published = [
          for (final r in reviews)
            if (r.published) r,
        ];
        return BeautyList(
          children: [
            if (published.isNotEmpty) _Summary(published),
            if (reviews.isEmpty) BeautyEmpty(s['reviewsEmpty']) else BeautySection(s['latestReviews']),
            for (final r in reviews) _Review(r),
          ],
        );
      },
    ),
  );
}

String _stars(int rating) => '★' * rating + '☆' * (5 - rating);

class _Summary extends StatelessWidget {
  const _Summary(this.published);
  final List<SalonReview> published;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final mean = published.fold(0, (sum, r) => sum + r.rating) / published.length;
    final soft = TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .76));
    return BeautyHero(
      colors: ZHomeColors.light.bannerGradient,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s['averageRating']} · ${s.plural('reviews', published.length)}', style: soft),
            const SizedBox(height: 6),
            Text(
              '${average(s.lang, published)} / 5',
              key: const Key('rating-average'),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            Text(_stars(mean.round()), semanticsLabel: '', style: const TextStyle(fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review(this.review);
  final SalonReview review;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BeautyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const BeautyIconTile(Icons.content_cut),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.serviceTitle,
                        style: TextStyle(fontWeight: FontWeight.w700, color: z.ink),
                      ),
                      Text(
                        _stars(review.rating),
                        semanticsLabel: '${review.rating} / 5',
                        style: const TextStyle(color: ProPalette.amber),
                      ),
                    ],
                  ),
                ),
                Text(formatDayLong(s.lang, review.createdAt), style: TextStyle(fontSize: 12, color: z.muted)),
              ],
            ),
            if (review.comment != null && review.comment!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.comment!, style: TextStyle(fontSize: 13, color: z.ink, height: 1.4)),
            ],
            if (!review.published) ...[const SizedBox(height: 6), BeautyChip(s['unpublished'], z.neutral)],
          ],
        ),
      ),
    );
  }
}
