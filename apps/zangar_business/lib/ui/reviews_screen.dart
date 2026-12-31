import 'biz_chrome.dart';
import 'biz_hero.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/review_complaints_api.dart';
import 'order_screen.dart';
import 'review_complaint_sheet.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';
import 'reviews_incomplete_notice.dart';

/// Customer reviews of the company's completed orders.
///
/// The partner contract exposes reviews per order only
/// (`GET /partner/booking-requests/{id}/review`); there is no aggregate
/// endpoint, so this screen reads the completed orders and then each
/// order's review and aggregates exactly what the server returns - it
/// never invents a rating, a count or an order.
///
/// A company may ask Control to check a review. The partner contract cannot
/// read complaints back, so the answer to a filing is shown only until the
/// screen is refreshed by hand or closed.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

typedef _ReviewRow = ({Order order, OrderReview review});

class _ReviewsScreenState extends State<ReviewsScreen> with LiveReload<ReviewsScreen> {
  List<_ReviewRow>? _rows;
  Object? _error;
  bool _loading = true;
  /// Orders whose review could not be read: the list and the average then miss them.
  int _unread = 0;
  /// Only the newest load may answer: an older failure must not mark fresh data incomplete.
  int _generation = 0;

  late final _complaintsApi = reviewComplaintsOf(widget.api);

  /// Server answers to complaints filed here, by review id.
  final _complaints = <String, ComplaintAnswer>{};

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    // The last failure stays until a load succeeds, so a retry does not flash the empty state.
    setState(() => _loading = true);
    try {
      final orders = await widget.api.list();
      final completed = orders.where((o) => o.status == OrderStatus.completed).toList();
      var unread = 0;
      final fetched = await Future.wait(completed.map((order) async {
        try {
          final feedback = await widget.api.feedback(order.id);
          final review = feedback.review;
          return review == null ? null : (order: order, review: review);
        } catch (_) {
          unread++; // one unreadable order must not hide the others
          return null;
        }
      }));
      final rows = [for (final row in fetched) ?row]
        ..sort((a, b) => b.review.createdAt.compareTo(a.review.createdAt));
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = null;
        _rows = rows;
        _unread = unread;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() {
    _complaints.clear();
    return _load();
  }

  Future<void> _complain(OrderReview review) async {
    final answer = await showReviewComplaint(context, api: _complaintsApi!, reviewId: review.id);
    if (answer != null && mounted) setState(() => _complaints[review.id] = answer);
  }

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['reviewsTitle']),
        actions: [
          IconButton(
            key: const Key('refresh-reviews'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _rows == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final error = _error;
    if (error != null && _rows == null) {
      if (isOfflineError(error)) {
        return ZOfflineState(
          key: const Key('reviews-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return ZErrorState(
        key: const Key('reviews-error'),
        title: s['reviewsFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final rows = _rows ?? const [];
    // A failed refresh or an unreadable order leaves the list incomplete: say so.
    final incomplete = _error != null || _unread > 0;
    if (rows.isEmpty && incomplete) {
      if (_error != null && isOfflineError(_error!)) {
        return ZOfflineState(key: const Key('reviews-offline'), title: s['offlineTitle'], message: s['offlineBody'], retryLabel: s['retry'], onRetry: _load);
      }
      return ZErrorState(
        key: const Key('reviews-error'),
        title: s['reviewsFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (rows.isEmpty) {
      return ZEmptyState(
        key: const Key('reviews-empty'),
        title: s['reviewsEmptyTitle'],
        message: s['reviewsEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final total = rows.fold<int>(0, (sum, row) => sum + row.review.rating);
    final average = (total / rows.length * 10).round() / 10;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: rows.length + (incomplete ? 2 : 1),
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          if (i == 0) {
            return BizHero(key: const Key('reviews-average'), gradient: moneyHeroGradient, children: [
              Text(s['reviewsAverage'], style: TextStyle(color: Colors.white.withValues(alpha: .75))),
              Text('$average / 5 · ${rows.length}',
                  key: const Key('reviews-average-value'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              Row(children: [
                for (var star = 1; star <= 5; star++)
                  Icon(star <= average.round() ? Icons.star : Icons.star_border, size: 20, color: Colors.white),
              ]),
            ]);
          }
          if (incomplete && i == 1) {
            return ReviewsIncompleteNotice(onRetry: _load);
          }
          final row = rows[i - (incomplete ? 2 : 1)];
          final review = row.review;
          return ZCard(
            key: Key('review-card-${row.order.id}'),
            onTap: () => _open(row.order),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (row.order.orderNumber.isNotEmpty)
                  Text(
                    '№ ${row.order.orderNumber}',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                  ),
                Text(row.order.serviceTitle, style: theme.textTheme.titleMedium),
                const SizedBox(height: ZSpace.xs),
                Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      Icon(star <= review.rating ? Icons.star : Icons.star_border, size: 20, color: colors.primary),
                    const SizedBox(width: ZSpace.sm),
                    Text('${review.rating} / 5'),
                  ],
                ),
                if (review.comment.isNotEmpty) ...[
                  const SizedBox(height: ZSpace.xs),
                  Text(review.comment),
                ],
                const SizedBox(height: ZSpace.xs),
                Text(
                  formatWhen(s.lang, review.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                ),
                if (_complaintsApi != null && review.id.isNotEmpty && PartnerAccessScope.of(context).canComplainAboutReviews)
                  ReviewComplaintAction(
                    reviewId: review.id,
                    answer: _complaints[review.id],
                    onComplain: () => _complain(review),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
