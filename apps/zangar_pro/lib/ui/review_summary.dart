import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'plural.dart';
import 'strings.dart';

/// «4,9»: the server average as the mocks print it.
String averageText(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

/// The V3.1 page header: the server average and the published and total counts. [onOpenRating] adds the way to the
/// per-star breakdown, which the frame does not have.
class ReviewSummaryCard extends StatelessWidget {
  const ReviewSummaryCard({super.key, required this.me, this.onOpenRating, this.averageKey});

  final ProMe me;
  final VoidCallback? onOpenRating;
  final Key? averageKey;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final rating = me.ratingAvg;
    final average = rating == null ? null : averageText(rating);
    return Column(
      key: const Key('rating-summary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (average != null)
          Semantics(
            label: s['a11yRating'].replaceAll('{n}', average),
            excludeSemantics: true,
            child: Text(
              average,
              key: averageKey,
              style: ZV31Text.display.copyWith(color: z.ink),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          '${s.plural('publishedReviews', me.publishedReviews)} · '
          '${s['reviewsTotal'].replaceAll('{n}', '${me.totalReviews}')}',
          style: ZV31Text.caption.copyWith(color: z.inkMuted),
        ),
        if (onOpenRating != null)
          Align(
            child: TextButton(
              key: const Key('my-rating'),
              onPressed: onOpenRating,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(s['ratingTitle'], style: ZV31Text.label.copyWith(color: z.primary)),
                  ),
                  const SizedBox(width: 4),
                  ZV31Icon(ZV31Glyph.chevronRight, size: 16, color: z.primary),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
