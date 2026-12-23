import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'pro_chrome.dart';
import 'review_card.dart';
import 'review_details_screen.dart';
import 'plural.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['reviewsTitle'])),
      body: _body(s, t, z),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final published = reviews.where((r) => r.published).toList();
    // Ref 61 rating chips: per-star counts are only honest when the loaded list
    // is the complete published set (the endpoint caps at 200) - hidden otherwise.
    final showChips =
        me != null &&
        me.publishedReviews > 0 &&
        published.length == me.publishedReviews;
    int countFor(int? rating) => rating == null
        ? published.length
        : published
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
          if (me != null && me.ratingAvg != null) _summary(s, t, z, me),
          const SizedBox(height: ZSpace.md),
          if (showChips) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (value, label) in <(int?, String)>[
                    (null, '${s['ratingFilterAll']} (${me.publishedReviews})'),
                    (5, '5 ★ (${countFor(5)})'),
                    (4, '4 ★ (${countFor(4)})'),
                    (3, '3 ★ (${countFor(3)})'),
                    (0, '1–2 ★ (${countFor(0)})'),
                  ]) ...[
                    ChoiceChip(
                      key: Key('review-filter-${value ?? 'all'}'),
                      selected: _ratingFilter == value,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _ratingFilter = value),
                      label: Text(
                        label,
                        semanticsLabel: value == null
                            ? null
                            : s['a11yRatingFilter']
                                  .replaceAll(
                                    '{n}',
                                    value == 0 ? '1–2' : '$value',
                                  )
                                  .replaceAll('{count}', '${countFor(value)}'),
                      ),
                      visualDensity: VisualDensity.compact,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _ratingFilter == value ? z.primary : z.ink,
                      ),
                      selectedColor: ProPalette.tile(dark),
                      backgroundColor: z.card,
                      side: BorderSide(
                        color: _ratingFilter == value
                            ? z.primary
                            : z.outline.withValues(alpha: 0.5),
                        width: _ratingFilter == value ? 1.4 : 1,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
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

  /// Ref 61 rating summary: server average with a star, the published review
  /// count, separated by a divider. The mock's «Мой рейтинг» link has no
  /// target screen in the Pro app and is not drawn.
  Widget _summary(Strings s, TextTheme t, ZangarColors z, ProMe me) {
    Widget cell(Widget value, String caption) => Expanded(
      child: MergeSemantics(
        child: Column(
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: value),
            const SizedBox(height: 2),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ],
        ),
      ),
    );
    final average = me.ratingAvg!.toStringAsFixed(1).replaceAll('.', ',');
    final big = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 28,
      fontWeight: FontWeight.w800,
      color: z.ink,
      height: 1.1,
    );
    return ZCard(
      key: const Key('rating-summary'),
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell(
              Semantics(
                label: s['a11yRating'].replaceAll('{n}', average),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(average, style: big),
                      const SizedBox(width: 4),
                      const Icon(Icons.star, size: 24, color: reviewStarColor),
                    ],
                  ),
                ),
              ),
              s['ratingAvgLabel'],
            ),
            VerticalDivider(width: ZSpace.md, color: z.outline),
            cell(Text('${me.publishedReviews}', style: big), s.plural('reviewsLower', me.publishedReviews)),
          ],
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
        builder: (_) => ReviewDetailsScreen(review: r, onOpenJob: _openJob),
      ),
    );
  }
}
