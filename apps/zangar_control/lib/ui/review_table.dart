import 'package:material_ui/material_ui.dart';

import '../reviews/reviews_api.dart';
import 'review_record.dart';

/// The queue column of the wide review screen. Client name and «has photos» are not in the list contract.
class ReviewTable extends StatelessWidget {
  const ReviewTable({super.key, required this.items, required this.selected, required this.onSelect, this.footer});

  final List<ControlReview> items;
  final String selected;
  final ValueChanged<ControlReview> onSelect;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          key: const Key('reviews-list'),
          children: [
            for (final r in items)
              ReviewQueueItem(key: Key('review-${r.id}'), review: r, selected: r.id == selected, onTap: () => onSelect(r)),
          ],
        ),
      ),
      ?footer,
    ],
  );
}
