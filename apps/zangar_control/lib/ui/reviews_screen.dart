import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../reviews/reviews_api.dart';
import 'access_denied_screen.dart';
import 'orders_screen.dart' show orderStatusLabel;
import 'strings.dart';

/// Reviews moderation queue (slots 076-080): filter by publication state, read the
/// review with its order context, publish or revoke public inclusion.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});

  final ReviewsApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool? _filter; // null = all, false = pending, true = published
  List<ControlReview>? _items;
  Object? _error;
  bool _loading = true;
  String? _busyId;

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
      final items = await widget.api.list(published: _filter);
      if (mounted) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _setPublished(ControlReview review, bool published) async {
    if (_busyId != null) return;
    final s = Strings.of(context);
    setState(() => _busyId = review.id);
    try {
      await widget.api.setPublished(review.id, published);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final error = _error;
    if (!_loading && error is ControlApiException && error.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return Column(
      key: const Key('reviews-body'),
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
              children: [
                for (final (value, key, labelKey) in <(bool?, String, String)>[
                  (null, 'reviews-filter-all', 'reviewsAll'),
                  (false, 'reviews-filter-pending', 'reviewsPending'),
                  (true, 'reviews-filter-published', 'reviewsPublishedFilter'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key(key),
                      label: Text(s[labelKey]),
                      selected: _filter == value,
                      onSelected: (_) => setState(() {
                        _filter = value;
                        _load();
                      }),
                    ),
                  ),
                IconButton(
                  key: const Key('reviews-refresh'),
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                  tooltip: s['refresh'],
                ),
              ],
            ),
          ),
        ),
        Expanded(child: _content(s)),
      ],
    );
  }

  Widget _content(Strings s) {
    if (_loading && _items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 120))],
      );
    }
    final error = _error;
    if (error != null && _items == null) {
      return ZErrorState(
        key: const Key('reviews-error'),
        title: s['dirFailed'],
        message: s['dirFailed'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final items = _items ?? const <ControlReview>[];
    if (items.isEmpty) {
      return ZEmptyState(key: const Key('reviews-empty'), title: s['reviewsEmpty']);
    }
    return ListView.separated(
      key: const Key('reviews-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, index) => _card(s, items[index]),
    );
  }

  Future<void> _showDetails(Strings s, ControlReview r) async {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s['rvDetails']),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: FutureBuilder<ControlReviewDetail>(
              key: Key('rv-detail-${r.id}'),
              future: widget.api.review(r.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 120);
                final d = snapshot.data;
                if (snapshot.hasError || d == null) {
                  return Text(s['dirFailed'], key: const Key('rv-detail-error'), style: t.bodyMedium?.copyWith(color: z.muted));
                }
                final rev = d.review;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${rev.orderNumber} · ${rev.serviceTitle}', style: t.titleMedium),
                    const SizedBox(height: ZSpace.sm),
                    fact(s['ordersThStatus'], orderStatusLabel(s, d.orderStatus)),
                    fact(s['ordersThTime'], formatWhen(s.lang, d.slot)),
                    fact(s['odAddress'], d.address),
                    fact(s['spThCompany'], rev.partnerName),
                    fact(s['catThCreated'], rev.createdAt.length >= 10 ? rev.createdAt.substring(0, 10) : rev.createdAt),
                    const SizedBox(height: ZSpace.xs),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 18, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 4),
                        Text('${rev.rating}', style: t.titleSmall),
                        const SizedBox(width: ZSpace.sm),
                        ZStatusBadge(
                          kind: rev.published ? ZStatusKind.success : ZStatusKind.pending,
                          label: rev.published ? s['reviewsPublishedFilter'] : s['reviewsPending'],
                        ),
                      ],
                    ),
                    if ((rev.comment ?? '').isNotEmpty) ...[
                      const SizedBox(height: ZSpace.sm),
                      Text(rev.comment!, style: t.bodyMedium),
                    ],
                    if (rev.punctual || rev.quality || rev.tidy) ...[
                      const SizedBox(height: ZSpace.sm),
                      Wrap(
                        spacing: ZSpace.xs,
                        runSpacing: ZSpace.xs,
                        children: [
                          if (rev.punctual) Chip(avatar: const Icon(Icons.check, size: 14), label: Text(s['reviewCriteriaPunctual']), visualDensity: VisualDensity.compact),
                          if (rev.quality) Chip(avatar: const Icon(Icons.check, size: 14), label: Text(s['reviewCriteriaQuality']), visualDensity: VisualDensity.compact),
                          if (rev.tidy) Chip(avatar: const Icon(Icons.check, size: 14), label: Text(s['reviewCriteriaTidy']), visualDensity: VisualDensity.compact),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
  }

  Widget _card(Strings s, ControlReview r) {
    final t = Theme.of(context).textTheme;
    final busy = _busyId == r.id;
    final criteria = [
      if (r.punctual) s['reviewCriteriaPunctual'],
      if (r.quality) s['reviewCriteriaQuality'],
      if (r.tidy) s['reviewCriteriaTidy'],
    ];
    return ZCard(
      key: Key('review-${r.id}'),
      onTap: () => _showDetails(s, r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.serviceTitle, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text('${r.partnerName} · ${r.orderNumber}', style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, size: 18, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 4),
                  Text('${r.rating}', style: t.titleSmall),
                ],
              ),
            ],
          ),
          if ((r.comment ?? '').isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Text(r.comment!, style: t.bodyMedium),
          ],
          if (criteria.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.xs,
              runSpacing: ZSpace.xs,
              children: [
                for (final c in criteria)
                  Chip(
                    avatar: const Icon(Icons.check, size: 14),
                    label: Text(c),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          const SizedBox(height: ZSpace.md),
          ZStatusBadge(
            kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
            label: r.published ? s['reviewsPublishedFilter'] : s['reviewsPending'],
          ),
          const SizedBox(height: ZSpace.sm),
          Align(
            alignment: Alignment.centerRight,
            child: r.published
                ? OutlinedButton(
                    key: Key('review-unpublish-${r.id}'),
                    onPressed: busy ? null : () => _setPublished(r, false),
                    child: Text(s['reviewUnpublish']),
                  )
                : FilledButton(
                    key: Key('review-publish-${r.id}'),
                    onPressed: busy ? null : () => _setPublished(r, true),
                    child: Text(s['reviewPublish']),
                  ),
          ),
          if (r.createdAt.isNotEmpty) ...[
            const SizedBox(height: ZSpace.xs),
            Text(r.createdAt.substring(0, r.createdAt.length < 10 ? r.createdAt.length : 10), style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}
