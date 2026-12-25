import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// Gold used by the rating stars of refs 61/62.
const reviewStarColor = ProPalette.amber;

/// Unfilled stars of refs 61/62 (solid grey, not an outline).
const emptyStarColor = Color(0xFFC4C9CF);

Widget starsRow(Strings s, int rating, {double size = 18}) => Semantics(
  label: s['a11yRating'].replaceAll('{n}', '$rating'),
  child: ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            Icons.star,
            size: size,
            color: i <= rating ? reviewStarColor : emptyStarColor,
          ),
      ],
    ),
  ),
);

/// «10 дек. 2026» - the review date of the ref 61 cards.
String reviewDate(String lang, DateTime t) {
  final base = formatDay(lang, t);
  return '$base${lang == 'ru' ? '.' : ''} ${t.year}';
}

/// Rating as the mock prints it («5,0»; «5.0» in English).
String ratingText(Strings s, int rating) =>
    '$rating${s.lang == 'en' ? '.0' : ',0'}';

/// One review of the ref 61 list: stars + score on the left, date on the right,
/// the full comment and a footer strip with the service and order number. The
/// reviewer's name/avatar are not part of the Pro contract (client identity is
/// hidden by rule); the published badge shows only for the not-published state
/// the mock has no counterpart for.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, required this.onTap});

  final ProReview review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = review;
    final comment = r.comment?.trim() ?? '';
    return ZCard(
      key: Key('review-${r.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    starsRow(s, r.rating, size: 17),
                    // The stars already speak the value.
                    ExcludeSemantics(
                      child: Text(
                        ratingText(s, r.rating),
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!r.published)
                      // Single line at any text scale: shrink instead of wrapping in the narrow card.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ZStatusBadge(
                          kind: ZStatusKind.pending,
                          label: s['notPublished'],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  reviewDate(s.lang, r.createdAt),
                  textAlign: TextAlign.end,
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(comment, style: t.bodyMedium?.copyWith(height: 1.4)),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark).withValues(alpha: dark ? 0.5 : 0.55),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.build_outlined, color: z.primary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.serviceTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(
                      color: z.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (r.orderNumber != null) ...[
                  const SizedBox(width: 8),
                  // Natural width (capped) so the service name is not squeezed to two lines.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      s['orderNumberTitle'].replaceAll('{n}', r.orderNumber!),
                      textAlign: TextAlign.end,
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
