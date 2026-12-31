import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_ui.dart';

/// The client's own review of a visit: the stars, the text and whether moderation has published it.
/// While it loads, or if it cannot be read, only the thank-you line is shown.
class OwnReview extends StatefulWidget {
  const OwnReview({super.key, required this.store, required this.id});
  final BeautyStore store;
  final String id;

  @override
  State<OwnReview> createState() => _OwnReviewState();
}

class _OwnReviewState extends State<OwnReview> {
  late final Future<SalonReview?> _review = _load();

  Future<SalonReview?> _load() async {
    try {
      return await widget.store.api.review(widget.id);
    } on BeautyException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Column(children: [
      Text(s['beRated'], style: zHomeText(size: u(26), color: c.hint)),
      FutureBuilder<SalonReview?>(
        future: _review,
        builder: (context, snap) {
          final review = snap.data;
          if (review == null) return const SizedBox.shrink();
          return Padding(
            padding: EdgeInsets.only(top: u(16)),
            child: BeautyCard(
              key: const Key('own-review'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(
                  label: s['beStars'].replaceAll('{n}', '${review.rating}'),
                  child: Row(children: [
                    for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_border_rounded, color: refStar, size: u(44)),
                  ]),
                ),
                if (review.comment case final comment? when comment.isNotEmpty)
                  Padding(padding: EdgeInsets.only(top: u(12)), child: Text(comment, style: zHomeText(size: u(28), color: c.ink, height: 1.3))),
                SizedBox(height: u(12)),
                Text(s[review.published ? 'beReviewPublished' : 'beReviewNotPublished'], style: zHomeText(size: u(24), color: c.hint)),
              ]),
            ),
          );
        },
      ),
    ]);
  }
}
