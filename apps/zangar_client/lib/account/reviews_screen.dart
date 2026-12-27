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

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final MyReview review;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final meta = [review.performerName, review.orderNumber, shortDate(review.createdAt)].whereType<String>().join(' · ');
    return AccountCard(children: [
      Padding(
        key: Key('review-${review.orderId}'),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(review.serviceTitle, style: zHomeText(size: 16, weight: FontWeight.w800, color: c.ink, height: 1.25)),
          const SizedBox(height: 4),
          Text(meta, style: zHomeText(size: 12.5, color: c.hint, height: 1.3)),
          const SizedBox(height: 8),
          Row(children: [
            Semantics(
              label: '${review.rating}/5',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_border_rounded, size: 20, color: const Color(0xFFF5A524)),
              ]),
            ),
            const Spacer(),
            Text(s[review.published ? 'accReviewPublished' : 'accReviewPending'], style: zHomeText(size: 12, weight: FontWeight.w700, color: c.accent)),
          ]),
          if (review.comment != null && review.comment!.isNotEmpty) ...[const SizedBox(height: 8), Text(review.comment!, style: zHomeText(size: 14, color: c.ink, height: 1.4))],
          if (review.reply != null && review.reply!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(12)),
              child: Text('${s['accReviewReply']}: ${review.reply}', style: zHomeText(size: 13, color: c.ink, height: 1.35)),
            ),
          ],
        ]),
      ),
    ]);
  }
}
