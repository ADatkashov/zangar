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
          TextButton(
            key: const Key('my-rating'),
            onPressed: onOpenRating,
            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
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
      ],
    );
  }
}

/// Rating chips: null = all, 5/4/3 = that star, 0 = 1-2 stars.
class ReviewFilterChips extends StatelessWidget {
  const ReviewFilterChips({
    super.key,
    required this.total,
    required this.countFor,
    required this.selected,
    required this.onSelected,
  });

  final int total;
  final int Function(int rating) countFor;
  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final value in const <int?>[null, 5, 4, 3, 0])
          Padding(padding: const EdgeInsets.only(right: 8), child: _chip(context, value)),
      ],
    ),
  );

  Widget _chip(BuildContext context, int? value) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final active = selected == value;
    final count = value == null ? total : countFor(value);
    final stars = value == 0 ? '1–2' : '$value';
    final color = active ? z.onPrimarySoft : z.ink;
    return ChoiceChip(
      key: Key('review-filter-${value ?? 'all'}'),
      selected: active,
      showCheckmark: false,
      onSelected: (_) => onSelected(value),
      label: value == null
          ? Text('${s['ratingFilterAll']} ($count)')
          : Semantics(
              label: s['a11yRatingFilter'].replaceAll('{n}', stars).replaceAll('{count}', '$count'),
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$stars '),
                  ZV31Icon(ZV31Glyph.star, size: 12, color: color),
                  Text(' ($count)'),
                ],
              ),
            ),
      labelStyle: ZV31Text.label.copyWith(color: color),
      backgroundColor: z.surface,
      selectedColor: z.primarySoft,
      side: BorderSide(color: active ? z.primary : z.controlBorder),
    );
  }
}
