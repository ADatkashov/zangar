import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'strings.dart';

Widget starsRow(int rating) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    for (var i = 1; i <= 5; i++)
      Icon(
        i <= rating ? Icons.star : Icons.star_border,
        size: 18,
        color: const Color(0xFFF59E0B),
      ),
  ],
);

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
      setState(() {
        _error = e;
        _loading = false;
      });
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
      return ZErrorState(
        key: const Key('reviews-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final reviews = _reviews ?? const <ProReview>[];
    if (reviews.isEmpty) {
      return ZEmptyState(
        key: const Key('reviews-empty'),
        title: s['reviewsEmptyTitle'],
        message: s['reviewsEmptyBody'],
      );
    }
    final me = _me;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          if (me != null && me.ratingAvg != null)
            ZCard(
              key: const Key('rating-summary'),
              child: Row(
                children: [
                  Column(
                    children: [
                      Text(
                        me.ratingAvg!.toStringAsFixed(1).replaceAll('.', ','),
                        style: t.headlineMedium,
                      ),
                      starsRow(me.ratingAvg!.round()),
                    ],
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['ratingTitle'], style: t.titleSmall),
                        Text(
                          '${s['reviewsCount']}: ${me.publishedReviews}',
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: ZSpace.md),
          for (final r in reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('review-${r.id}'),
                onTap: () => _open(r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        starsRow(r.rating),
                        Text('${r.rating},0', style: t.titleSmall),
                        ZStatusBadge(
                          kind: r.published
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: r.published
                              ? s['published']
                              : s['notPublished'],
                        ),
                      ],
                    ),
                    if (r.comment != null && r.comment!.trim().isNotEmpty) ...[
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        r.comment!,
                        style: t.bodyMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      '${r.serviceTitle} · ${formatWhen(s.lang, r.createdAt)}',
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _open(ProReview r) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['reviewDetails'])),
          body: ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        starsRow(r.rating),
                        Text('${r.rating},0', style: t.titleLarge),
                        ZStatusBadge(
                          kind: r.published
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: r.published
                              ? s['published']
                              : s['notPublished'],
                        ),
                      ],
                    ),
                    Text(
                      '${r.serviceTitle}${r.orderNumber == null ? '' : ' · № ${r.orderNumber}'}',
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                    Text(
                      formatWhen(s.lang, r.createdAt),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    if (r.comment != null && r.comment!.trim().isNotEmpty) ...[
                      const SizedBox(height: ZSpace.sm),
                      Text(r.comment!, style: t.bodyLarge),
                    ],
                    if (r.punctual != null ||
                        r.quality != null ||
                        r.tidy != null) ...[
                      const Divider(height: ZSpace.lg),
                      Text(s['criteria'], style: t.titleSmall),
                      const SizedBox(height: ZSpace.xs),
                      Wrap(
                        spacing: ZSpace.xs,
                        children: [
                          if (r.punctual != null)
                            Chip(
                              label: Text(
                                '${s['critPunctual']}: ${r.punctual! ? '✓' : '—'}',
                              ),
                            ),
                          if (r.quality != null)
                            Chip(
                              label: Text(
                                '${s['critQuality']}: ${r.quality! ? '✓' : '—'}',
                              ),
                            ),
                          if (r.tidy != null)
                            Chip(
                              label: Text(
                                '${s['critTidy']}: ${r.tidy! ? '✓' : '—'}',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
