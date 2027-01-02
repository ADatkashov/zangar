import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDay;
import 'kit.dart';
import 'strings.dart';
import 'v31.dart';
import 'workspaces.dart';

/// Average of the published ratings with one decimal, with the locale's decimal sign.
String average(String lang, List<SalonReview> published) {
  final value = (published.fold(0, (sum, r) => sum + r.rating) / published.length).toStringAsFixed(1);
  return lang == 'en' ? value : value.replaceAll('.', ',');
}

/// Reviews of this specialist's visits (Figma V3.1 `127:204314`). The server exposes no client identity and no reply.
class BeautyReviewsScreen extends StatelessWidget {
  const BeautyReviewsScreen({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  Widget build(BuildContext context) => BeautyV31Page(
    title: BeautyStrings.of(context)['reviews'],
    body: BeautyLoad<List<SalonReview>>(
      load: beauty.api.reviews,
      changes: beauty.changes,
      builder: (context, reviews, _) {
        final s = BeautyStrings.of(context);
        final z = ZV31.of(context);
        final published = [
          for (final r in reviews)
            if (r.published) r,
        ];
        return BeautyList(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (published.isNotEmpty) ...[
              Text(
                average(s.lang, published),
                key: const Key('rating-average'),
                semanticsLabel: '${s['averageRating']} ${average(s.lang, published)}',
                style: ZV31Text.display.copyWith(color: z.ink),
              ),
              const SizedBox(height: 8),
              Text(s.plural('reviews', published.length), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
            if (reviews.isEmpty) BeautyEmptyLine(s['reviewsEmpty']),
            for (final r in reviews) ...[const SizedBox(height: 8), _row(s, r)],
          ],
        );
      },
    ),
  );

  /// An unpublished review is not in the average, so the row says so.
  Widget _row(BeautyStrings s, SalonReview r) {
    final comment = r.comment?.trim() ?? '';
    return ZV31ListRow(
      title: '★ ${r.rating} · ${r.serviceTitle}',
      subtitle: [
        comment.isEmpty ? s['noComment'] : '«$comment»',
        formatDay(s.lang, r.createdAt),
        if (!r.published) s['unpublished'],
      ].join(' · '),
    );
  }
}
