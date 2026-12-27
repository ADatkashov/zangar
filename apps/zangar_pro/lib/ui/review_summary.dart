import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'plural.dart';
import 'pro_chrome.dart';
import 'review_card.dart';
import 'strings.dart';

/// «4,9»: the server average as the mocks print it.
String averageText(double value) =>
    value.toStringAsFixed(1).replaceAll('.', ',');

/// Ref 61 rating summary: server average with a star, the published review
/// count and the «Мой рейтинг» link to ref 63. The link drops under the two
/// figures when the row is too narrow for three cells.
class ReviewSummaryCard extends StatelessWidget {
  const ReviewSummaryCard({
    super.key,
    required this.me,
    required this.onOpenRating,
  });

  final ProMe me;
  final VoidCallback onOpenRating;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final average = averageText(me.ratingAvg!);
    final figures = IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Semantics(
              label: s['a11yRating'].replaceAll('{n}', average),
              excludeSemantics: true,
              child: _cell(
                context,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(average, style: _figure(z)),
                    const SizedBox(width: 4),
                    const Icon(Icons.star, size: 24, color: reviewStarColor),
                  ],
                ),
                s['ratingAvgLabel'],
              ),
            ),
          ),
          VerticalDivider(width: 6, color: z.outline),
          Expanded(
            flex: 3,
            child: _cell(
              context,
              Text('${me.publishedReviews}', style: _figure(z)),
              s.plural('reviewsLower', me.publishedReviews),
            ),
          ),
        ],
      ),
    );
    return ZCard(
      key: const Key('rating-summary'),
      padding: const EdgeInsets.fromLTRB(6, 12, 8, 12),
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (box.maxWidth < 300 * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                figures,
                const SizedBox(height: ZSpace.sm),
                _ratingLink(context),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: figures),
              const SizedBox(width: 4),
              _ratingLink(context),
            ],
          );
        },
      ),
    );
  }

  TextStyle _figure(ZangarColors z) => TextStyle(
    fontFamily: 'Manrope',
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: z.ink,
    height: 1.1,
  );

  Widget _cell(BuildContext context, Widget value, String caption) {
    final z = ZangarColors.of(context);
    return MergeSemantics(
      child: Column(
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: value),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              caption,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: z.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ratingLink(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? z.ink : z.primary;
    return Material(
      color: ProPalette.tile(dark),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const Key('my-rating'),
        borderRadius: BorderRadius.circular(12),
        onTap: onOpenRating,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 14, 4, 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bar_chart, size: 18, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  s['ratingTitle'],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: z.ink,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ref 61 rating chips: null = all, 5/4/3 = that star, 0 = 1-2 stars.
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
        for (final value in const <int?>[null, 5, 4, 3, 0]) ...[
          _chip(context, value),
          const SizedBox(width: 4),
        ],
      ],
    ),
  );

  Widget _chip(BuildContext context, int? value) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = selected == value;
    final count = value == null ? total : countFor(value);
    final stars = value == 0 ? '1–2' : '$value';
    return ChoiceChip(
      key: Key('review-filter-${value ?? 'all'}'),
      selected: active,
      showCheckmark: false,
      onSelected: (_) => onSelected(value),
      label: Text.rich(
        TextSpan(
          children: value == null
              ? [TextSpan(text: '${s['ratingFilterAll']} ($count)')]
              : [
                  TextSpan(text: '$stars '),
                  const TextSpan(
                    text: '★',
                    style: TextStyle(color: reviewStarColor),
                  ),
                  TextSpan(text: ' ($count)'),
                ],
        ),
        semanticsLabel: value == null
            ? null
            : s['a11yRatingFilter']
                  .replaceAll('{n}', stars)
                  .replaceAll('{count}', '$count'),
      ),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      labelPadding: const EdgeInsets.symmetric(horizontal: 5),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: active && !dark ? z.primary : z.ink,
      ),
      selectedColor: ProPalette.tile(dark),
      backgroundColor: z.card,
      side: BorderSide(
        color: active ? z.primary : z.outline.withValues(alpha: 0.5),
        width: active ? 1.4 : 1,
      ),
      shape: const StadiumBorder(),
    );
  }
}
