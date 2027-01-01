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

  /// No V3.1 frame shows the client's review inside a visit: the card of "Reviews · mine" (127:104252) is used.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Column(children: [
      Text(s['beRated'], style: muted),
      FutureBuilder<SalonReview?>(
        future: _review,
        builder: (context, snap) {
          final review = snap.data;
          if (review == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: BeautyCard(
              key: const Key('own-review'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                Semantics(
                  label: s['beStars'].replaceAll('{n}', '${review.rating}'),
                  child: Row(children: [
                    for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_border_rounded, color: refStar, size: 20),
                  ]),
                ),
                if (review.comment case final comment? when comment.isNotEmpty) Text(comment, style: ZV31Text.body.copyWith(color: z.ink)),
                Text(s[review.published ? 'beReviewPublished' : 'beReviewNotPublished'], style: muted),
              ]),
            ),
          );
        },
      ),
    ]);
  }
}
