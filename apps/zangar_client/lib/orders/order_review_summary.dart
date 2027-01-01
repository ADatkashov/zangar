import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'orders_models.dart';

/// The customer's own review of the order.
class OrderReviewSummary extends StatelessWidget {
  const OrderReviewSummary({super.key, required this.review});
  final OrderReviewData review;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final crit = [if (review.punctual) s['rvCritPunctual'], if (review.quality) s['rvCritQuality'], if (review.tidy) s['rvCritTidy']];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        key: const Key('history-review'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Row(children: [for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 24, color: z.accent)]),
            Text(review.published ? s['orReviewPublished'] : s['orReviewPending'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
            if (review.comment != null && review.comment!.isNotEmpty) Text(review.comment!, style: ZV31Text.body.copyWith(color: z.ink)),
            if (crit.isNotEmpty) Text(s['rvCriteriaDone'].replaceAll('{c}', crit.join(', ')), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
      ),
    );
  }
}
