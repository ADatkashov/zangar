import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'pro_chrome.dart';
import 'review_card.dart';
import 'review_details_screen.dart';
import 'rating_screen.dart';
import 'review_summary.dart';
import 'live_value.dart';
import 'load_error_state.dart';
import 'strings.dart';

/// The specialist's own customer reviews (refs 61–63). The headline rating comes from /pro/me
/// (published reviews only, computed by the server); the list shows every own review with its state.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  List<ProReview>? _reviews;
  ProMe? _me;
  Object? _error;
  bool _loading = true;

  /// Ref 61 rating filter: null = all, 5/4/3 = that star, 0 = 1-2 stars.
  int? _ratingFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reviews = await widget.api.reviews();
      final me = await widget.api.me();
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _me = me;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _reviews);
      _error = e;
      setState(() => _loading = false);
    }
  }

  static const _topics = {RealtimeTopics.review};

  Future<void> _refresh() async {
    if (_loading) return;
    final reviews = await widget.api.reviews();
    final me = await widget.api.me();
    if (mounted && !_loading) {
      setState(() {
        _reviews = reviews;
        _me = me;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return RealtimeRefresh(
      topics: _topics,
      onRefresh: _refresh,
      child: Scaffold(
        appBar: AppBar(title: Text(s['reviewsTitle'])),
        body: _body(s, t, z),
      ),
    );
  }

  Widget _body(Strings s, TextTheme t, ZangarColors z) {
    if (_loading && _reviews == null) {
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
    if (_error != null && _reviews == null) {
      return ProLoadErrorState(
        key: const Key('reviews-error'),
        error: _error!,
        onRetry: _load,
      );
    }
    final reviews = _reviews ?? const <ProReview>[];
    if (reviews.isEmpty) {
      final z = ZangarColors.of(context);
      final dark = Theme.of(context).brightness == Brightness.dark;
      return ProCenteredState(
        key: const Key('reviews-empty'),
        titleSize: 22,
        illustration: const ProReviewsStateIllustration(),
        title: s['reviewsEmptyTitle'],
        message: s['reviewsEmptyBody'],
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, color: z.primary, size: 24),
              const SizedBox(width: 12),
              Expanded(child: Text(s['reviewsEmptyInfo'])),
            ],
          ),
        ),
      );
    }
    final me = _me;
    final published = reviews.where((r) => r.published).toList();
    // Ref 61 rating chips: per-star counts are only honest when the loaded list
    // is the complete published set (the endpoint caps at 200) - hidden otherwise.
    final showChips =
        me != null &&
        me.publishedReviews > 0 &&
        published.length == me.publishedReviews;
    int countFor(int rating) => published
        .where((r) => rating == 0 ? r.rating <= 2 : r.rating == rating)
        .length;
    final shown = _ratingFilter == null
        ? reviews
        : reviews
              .where(
                (r) =>
                    r.published &&
                    (_ratingFilter == 0
                        ? r.rating <= 2
                        : r.rating == _ratingFilter),
              )
              .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          if (me != null && me.ratingAvg != null)
            ReviewSummaryCard(me: me, onOpenRating: () => _openRating(me)),
          const SizedBox(height: ZSpace.md),
          if (showChips) ...[
            ReviewFilterChips(
              total: me.publishedReviews,
              countFor: countFor,
              selected: _ratingFilter,
              onSelected: (value) => setState(() => _ratingFilter = value),
            ),
            const SizedBox(height: ZSpace.md),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: Text(
                s['reviewsEmptyTitle'],
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            ),
          for (final r in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ReviewCard(review: r, onTap: () => _open(r)),
            ),
        ],
      ),
    );
  }

  /// Ref 63: rating breakdown over the already loaded reviews.
  void _openRating(ProMe me) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveValue<(ProMe, List<ProReview>)>(
          initial: (me, _reviews ?? const []),
          topics: _topics,
          load: () async => (await widget.api.me(), await widget.api.reviews()),
          builder: (_, v) => RatingScreen(me: v.$1, reviews: v.$2),
        ),
      ),
    );
  }

  /// Ref 62: opens the reviewed job (loaded fresh from the server list by booking id).
  Future<void> _openJob(String bookingId) async {
    final s = Strings.of(context);
    try {
      final jobs = await widget.api.list();
      final job = jobs.where((j) => j.id == bookingId).firstOrNull;
      if (!mounted) return;
      if (job == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s['loadFailedBody'])));
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => JobScreen(job: job, api: widget.api),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['loadFailedBody'])));
    }
  }

  void _open(ProReview r) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveValue<ProReview>(
          initial: r,
          topics: _topics,
          load: () async => (await widget.api.reviews()).where((x) => x.id == r.id).firstOrNull,
          builder: (_, current) => ReviewDetailsScreen(review: current, onOpenJob: _openJob),
        ),
      ),
    );
  }
}
