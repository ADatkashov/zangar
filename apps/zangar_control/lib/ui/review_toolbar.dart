import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'review_range_button.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// Search, period and rating filter of the review queue. With [wide] they are filter chips on one wrapping row,
/// after [leading].
class ReviewToolbar extends StatelessWidget {
  const ReviewToolbar({
    super.key,
    required this.controller,
    required this.onSearch,
    required this.range,
    required this.onRange,
    required this.rating,
    required this.onRating,
    this.wide = false,
    this.leading = const [],
    this.periodLabel,
  });
  final TextEditingController controller;
  final VoidCallback onSearch;
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onRange;
  final int? rating;

  /// 0 clears the filter.
  final ValueChanged<int> onRating;
  final bool wide;
  final List<Widget> leading;
  final String? periodLabel;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = v31Of(context);
    final search = TextField(
      key: const Key('rv-search'),
      controller: controller,
      maxLength: 120,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => onSearch(),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: s['rvSearch'],
        suffixIcon: IconButton(onPressed: onSearch, icon: const Icon(Icons.search), tooltip: s['rvSearch']),
      ),
    );
    final ratingMenu = PopupMenuButton<int>(
      key: const Key('rv-rating'),
      tooltip: s['rvRating'],
      onSelected: onRating,
      itemBuilder: (_) => [
        for (var i = 0; i <= 5; i++) PopupMenuItem(value: i, child: Text(i == 0 ? s['reviewsAll'] : '$i ★')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
          decoration: BoxDecoration(
            color: rating == null ? c.surface : c.primarySoft,
            border: Border.all(color: rating == null ? c.controlBorder : c.primary),
            borderRadius: BorderRadius.circular(c.radiusChip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (wide) Flexible(child: Text('${s['rvRating']}  ', style: ZV31Text.label.copyWith(color: c.ink))),
              Text(
                rating == null ? '${s['reviewsAll']} ' : '$rating ',
                key: const Key('rv-rating-label'),
                style: ZV31Text.label.copyWith(color: c.ink),
              ),
              Icon(Icons.star, size: 16, color: c.warningFg),
              Icon(Icons.expand_more, size: 16, color: c.ink),
            ],
          ),
        ),
      ),
    );
    if (wide) {
      return V31ChipRow(
        children: [
          ...leading,
          ratingMenu,
          ReviewRangeButton(range: range, onChanged: onRange, chipLabel: periodLabel),
          SizedBox(width: 280, child: search),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          Expanded(child: search),
          ReviewRangeButton(range: range, onChanged: onRange),
          ratingMenu,
        ],
      ),
    );
  }
}
