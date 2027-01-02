import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import 'company_reviews.dart';
import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/review_complaints_api.dart';
import 'order_screen.dart';
import 'price_format.dart';
import 'review_complaint_sheet.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';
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

class _ReviewsScreenState extends State<ReviewsScreen> with LiveReload<ReviewsScreen> {
  List<ReviewRow>? _rows;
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
      final read = await readCompanyReviews(widget.api);
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = null;
        _rows = read.rows;
        _unread = read.unread;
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
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    return V31Page(title: s['hubReviews'], backLabel: s['back'], body: _body(context, s));
  }

  Widget _body(BuildContext context, Strings s) {
    if (_loading && _rows == null) {
      return ListView(
        padding: const EdgeInsets.all(v31Gutter),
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
    if (error != null && _rows == null) return ReviewsFailure(error: error, keyPrefix: 'reviews', onRetry: _load);
    final rows = _rows ?? const [];
    // A failed refresh or an unreadable order leaves the list incomplete: say so.
    final incomplete = _error != null || _unread > 0;
    if (rows.isEmpty && incomplete) return ReviewsFailure(error: _error, keyPrefix: 'reviews', onRetry: _load);
    if (rows.isEmpty) {
      return BizEmptyState(
        key: const Key('reviews-empty'),
        title: s['reviewsEmptyTitle'],
        message: s['reviewsEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 24),
        children: [
          V31Stat(
            key: const Key('reviews-average'),
            label: s['reviewsAverage'],
            value: averageRating(s.lang, rows),
            valueKey: const Key('reviews-average-value'),
            hint: '${rows.length} ${pluralWord(s, 'reviewsCountWord', rows.length)}',
          ),
          const SizedBox(height: 8),
          if (incomplete) ReviewsIncompleteNotice(onRetry: _load),
          for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(), _row(context, s, row)],
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              key: const Key('refresh-reviews'),
              onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(s['refresh']),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Strings s, ReviewRow row) {
    final review = row.review;
    final said = [?row.order.customerName, if (review.comment.isNotEmpty) review.comment].join(' · ');
    return Column(
      key: Key('review-card-${row.order.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZV31ListRow(
          title: '${s['reviewsRating'].replaceAll('{n}', '${review.rating}')} · ${row.order.serviceTitle}',
          subtitle: said.isEmpty ? null : said,
          onTap: () => _open(row.order),
        ),
        if (_complaintsApi != null && review.id.isNotEmpty && PartnerAccessScope.of(context).canComplainAboutReviews)
          ReviewComplaintAction(
            reviewId: review.id,
            answer: _complaints[review.id],
            onComplain: () => _complain(review),
          ),
      ],
    );
  }
}
