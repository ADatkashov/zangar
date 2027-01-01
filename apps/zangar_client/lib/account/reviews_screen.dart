import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../ui/strings.dart';
import 'account_api.dart';
import 'account_widgets.dart';

String shortDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year}';
}

/// Profile → My reviews: the reviews the signed-in user has left, newest first.
class MyReviewsScreen extends StatefulWidget {
  const MyReviewsScreen({super.key, required this.api});
  final AccountApi api;

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  List<MyReview>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _failed = false);
    try {
      final items = await widget.api.myReviews();
      if (mounted) {
        setState(() {
          _items = items;
          _failed = false;
        });
      }
    } on Object {
      if (mounted && !silent) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final items = _items;
    return RealtimeRefresh(topics: const {RealtimeTopics.review}, onRefresh: () => _load(silent: true), child: AccountPage(
      listKey: const Key('my-reviews'),
      title: s['accReviews'],
      backLabel: s['detailsBack'],
      children: [
        if (_failed) ...[
          Text(s['accReviewsFailed'], key: const Key('my-reviews-failed'), textAlign: TextAlign.center, style: zHomeText(size: 15, color: c.ink)),
          const SizedBox(height: 12),
          Center(child: FilledButton(key: const Key('my-reviews-retry'), onPressed: _load, child: Text(s['retry']))),
        ] else if (items == null)
          const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
        else if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(s['accReviewsEmpty'], key: const Key('my-reviews-empty'), textAlign: TextAlign.center, style: zHomeText(size: 15, color: c.hint, height: 1.4)),
          )
        else
          for (final r in items) Padding(padding: const EdgeInsets.only(bottom: 12), child: _ReviewCard(review: r)),
      ],
    ));
  }
}

/// One review (V3.1 127:104252): the service, its moderation badge, the rating, the text and the company's reply.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final MyReview review;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Not on the frame: who, which order and when.
    final meta = [review.performerName, review.orderNumber, shortDate(review.createdAt)].whereType<String>().join(' · ');
    return AccountCard(children: [
      AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final (Color fg, Color bg) = review.published ? (z.successFg, z.successBg) : (z.inkMuted, z.surfaceAlt);
        return Container(
          width: double.infinity,
          key: Key('review-${review.orderId}'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            Text(review.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            Container(
              key: Key('review-status-${review.orderId}'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
              child: Text(s[review.published ? 'accReviewPublished' : 'accReviewPending'], style: ZV31Text.microStrong.copyWith(color: fg)),
            ),
            Semantics(
              label: '${review.rating}/5',
              excludeSemantics: true,
              child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                ZV31Icon(ZV31Glyph.star, size: 16, color: z.accent),
                // The rating is a whole number of stars; English writes the decimal with a point.
                Text('${review.rating}${s.lang == 'en' ? '.' : ','}0', style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ]),
            ),
            if (review.comment != null && review.comment!.isNotEmpty) Text(review.comment!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
            if (review.reply != null && review.reply!.isNotEmpty) Text('${s['accReviewReply']}: ${review.reply}', style: ZV31Text.caption.copyWith(color: z.ink)),
            Text(meta, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        );
      }),
    ]);
  }
}
