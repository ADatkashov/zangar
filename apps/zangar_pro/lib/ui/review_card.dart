import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// «28 дек», with the year when it is not the current one.
String reviewDate(String lang, DateTime t) =>
    t.year == CityTime.now().year ? formatDay(lang, t) : '${formatDay(lang, t)} ${t.year}';

/// The score with its star, spoken once as «rating n of 5».
class ReviewScore extends StatelessWidget {
  const ReviewScore({super.key, required this.rating, required this.style, required this.starSize, this.suffix = ''});

  final int rating;
  final TextStyle style;
  final double starSize;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      label: Strings.of(context)['a11yRating'].replaceAll('{n}', '$rating'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZV31Icon(ZV31Glyph.star, size: starSize, color: z.ink),
          SizedBox(width: starSize / 4),
          Text('$rating$suffix', style: style.copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// One row of the reviews list (Figma V3.1 `127:203922`): score and service, then the comment, the date, the order
/// number and, while not published, its state. The Pro contract hides the client's identity.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, required this.onTap});

  final ProReview review;
  final VoidCallback onTap;

  /// One part of the second line with the separator that follows it, so a line never starts with a dot.
  Widget _part(BuildContext context, String part, {required bool last}) {
    final style = ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted);
    // The state stays on one line at any text scale: it shrinks instead of wrapping.
    if (last && !review.published) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(part, style: style),
      );
    }
    if (last) return Text(part, style: style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(child: Text(part, style: style)),
        ExcludeSemantics(child: Text(' ·', style: style)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final r = review;
    final comment = r.comment?.trim() ?? '';
    final meta = [
      comment.isEmpty ? s['reviewNoComment'] : '«$comment»',
      reviewDate(s.lang, r.createdAt),
      if (r.orderNumber != null) '№${r.orderNumber}',
      if (!r.published) s['notPublished'],
    ];
    return MergeSemantics(
      child: InkWell(
        key: Key('review-${r.id}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ReviewScore(rating: r.rating, style: ZV31Text.subtitle, starSize: 14, suffix: ' · '),
                          Expanded(
                            child: Text(r.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 4,
                        children: [
                          for (final (i, part) in meta.indexed) _part(context, part, last: i == meta.length - 1),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
