import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'review_range_button.dart';
import 'strings.dart';
import 'control_palette.dart';

/// Search, period and rating filter of the review queue.
class ReviewToolbar extends StatelessWidget {
  const ReviewToolbar({
    super.key,
    required this.controller,
    required this.onSearch,
    required this.range,
    required this.onRange,
    required this.rating,
    required this.onRating,
    required this.showLabel,
  });
  final TextEditingController controller;
  final VoidCallback onSearch;
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onRange;
  final int? rating;

  /// 0 clears the filter.
  final ValueChanged<int> onRating;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          Expanded(
            child: TextField(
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
            ),
          ),
          ReviewRangeButton(range: range, onChanged: onRange),
          PopupMenuButton<int>(
            key: const Key('rv-rating'),
            tooltip: s['rvRating'],
            onSelected: onRating,
            itemBuilder: (_) => [
              for (var i = 0; i <= 5; i++) PopupMenuItem(value: i, child: Text(i == 0 ? s['reviewsAll'] : '$i ★')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showLabel) Text('${s['rvRating']}  '),
                  Text(rating == null ? '${s['reviewsAll']} ' : '$rating ', key: const Key('rv-rating-label')),
                  const Icon(Icons.star, size: 18, color: controlAmber),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
