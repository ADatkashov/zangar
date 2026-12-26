import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'orders_models.dart';

/// The customer's own review of the order.
class OrderReviewSummary extends StatelessWidget {
  const OrderReviewSummary({super.key, required this.review});
  final OrderReviewData review;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final crit = [if (review.punctual) s['rvCritPunctual'], if (review.quality) s['rvCritQuality'], if (review.tidy) s['rvCritTidy']];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        key: const Key('history-review'),
        padding: EdgeInsets.all(u(28)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: u(46), color: refStar)]),
          SizedBox(height: u(8)),
          Text(review.published ? s['orReviewPublished'] : s['orReviewPending'], style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.hint)),
          if (review.comment != null && review.comment!.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(10)), child: Text(review.comment!, style: zHomeText(size: u(30), color: c.ink, height: 1.35))),
          if (crit.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(10)), child: Text(s['rvCriteriaDone'].replaceAll('{c}', crit.join(', ')), style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
        ]),
      ),
    );
  }
}
