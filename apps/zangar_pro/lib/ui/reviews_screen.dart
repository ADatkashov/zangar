import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'state_illustrations.dart';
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
      final z = ZangarColors.of(context);
      final dark = Theme.of(context).brightness == Brightness.dark;
      return ProCenteredState(
        key: const Key('reviews-empty'),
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
                    (_ratingFilter == 0 ? r.rating <= 2 : r.rating == _ratingFilter),
              )
              .toList();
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
                      label: Text(label),
                      labelStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _ratingFilter == value ? Colors.white : z.ink,
                      ),
                      selectedColor: const Color(0xFF047857),
                      backgroundColor: z.card,
                      side: BorderSide(color: z.outline.withValues(alpha: 0.5)),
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

  /// Ref 62: opens the reviewed job (loaded fresh from the server list by booking id).
  Future<void> _openJob(String bookingId) async {
    final s = Strings.of(context);
    try {
      final jobs = await widget.api.list();
      final job = jobs.where((j) => j.id == bookingId).firstOrNull;
      if (!mounted) return;
      if (job == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s['loadFailedBody'])));
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => JobScreen(job: job, api: widget.api),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(s['loadFailedBody'])));
    }
  }

  void _open(ProReview r) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['reviewDetails'])),
          body: ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              // Ref 62 order card: icon tile, order number + service, completed pill, chevron to the job.
              ZCard(
                child: InkWell(
                  key: const Key('review-order-card'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openJob(r.bookingId),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final tile = Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: ProPalette.tile(dark),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.build_outlined,
                            color: z.primary,
                            size: 24,
                          ),
                        );
                        final title = Text(
                          r.orderNumber == null
                              ? r.serviceTitle
                              : s['orderNumberTitle'].replaceAll(
                                  '{n}',
                                  r.orderNumber!,
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        );
                        final subtitle = r.orderNumber == null
                            ? null
                            : Text(
                                r.serviceTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodyMedium?.copyWith(color: z.muted),
                              );
                        final pill = ProStatusPill(
                          status: JobStatus.completed,
                          label: statusLabel(s, JobStatus.completed),
                        );
                        final chevron = Icon(
                          Icons.chevron_right,
                          color: z.muted,
                          size: 24,
                        );
                        // Narrow phones (the ref canvas is 369dp): the pill drops to the
                        // subtitle line so the order number never truncates mid-word.
                        if (constraints.maxWidth < 380) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  tile,
                                  const SizedBox(width: 12),
                                  Expanded(child: title),
                                  chevron,
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child:
                                        subtitle ??
                                        const SizedBox.shrink(),
                                  ),
                                  pill,
                                ],
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            tile,
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [title, ?subtitle],
                              ),
                            ),
                            pill,
                            const SizedBox(width: 4),
                            chevron,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        starsRow(r.rating),
                        const Spacer(),
                        Text(
                          '${r.rating}${s.lang == 'en' ? '.0' : ',0'}',
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatWhen(s.lang, r.createdAt),
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                        ),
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
              const SizedBox(height: ZSpace.md),
              FilledButton(
                key: const Key('review-to-job'),
                onPressed: () => _openJob(r.bookingId),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['toJob']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
