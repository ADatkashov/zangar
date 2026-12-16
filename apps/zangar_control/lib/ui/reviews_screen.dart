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
  String? _selected;
  Future<ControlReviewDetail>? _detail;
  int _generation = 0;
  final _search = TextEditingController();
  String _query = '';
  int? _rating;
  int _offset = 0;
  static const _size = 10;
  bool _hasNext = false;
  ReviewSummary? _summary;
  bool _summaryFailed = false;
  int _summaryGeneration = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final generation = ++_summaryGeneration;
    try {
      final result = await widget.api.summary();
      if (mounted && generation == _summaryGeneration) {
        setState(() {
          _summary = result;
          _summaryFailed = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _summaryGeneration) {
        setState(() {
          _summary = null;
          _summaryFailed = true;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSummary();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _items = null;
      _error = null;
    });
    try {
      final items = await widget.api.list(
        published: _filter,
        q: _query,
        rating: _rating,
        limit: _size + 1,
        offset: _offset,
      );
      if (mounted && generation == _generation && items.isEmpty && _offset > 0) {
        _offset = 0;
        await _load();
        return;
      }
      if (mounted && generation == _generation) {
        setState(() {
          _hasNext = items.length > _size;
          _items = items.take(_size).toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && generation == _generation) {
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
      if (!mounted) return;
      setState(() {
        _selected = null;
        _detail = null;
      });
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
    final selected = _selected;
    if (selected != null) return _details(s, selected);
    return Column(
      key: const Key('reviews-body'),
      children: [
        if (_desktop) _dashboard(s),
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
                      onSelected: _busyId != null
                          ? null
                          : (_) {
                              _offset = 0;
                              _filter = value;
                              _load();
                            },
                    ),
                  ),
                IconButton(
                  key: const Key('reviews-refresh'),
                  onPressed: _loading || _busyId != null
                      ? null
                      : () {
                          _loadSummary();
                          _load();
                        },
                  icon: const Icon(Icons.refresh),
                  tooltip: s['refresh'],
                ),
              ],
            ),
          ),
        ),
        _toolbar(s),
        Expanded(child: _content(s)),
        if ((_items ?? []).isNotEmpty && (_offset > 0 || _hasNext)) _pager(s),
      ],
    );
  }

  bool get _desktop =>
      MediaQuery.sizeOf(context).width >= 1400 &&
      MediaQuery.sizeOf(context).height >= 700 &&
      MediaQuery.textScalerOf(context).scale(14) <= 16;

  Widget _dashboard(Strings s) {
    final summary = _summary;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ZSpace.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s['rvAll'], style: t.titleLarge),
              if (summary != null) ZStatusBadge(kind: ZStatusKind.neutral, label: '${s['rvTotal']} · ${summary.total}'),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          if (_summaryFailed)
            TextButton.icon(onPressed: _loadSummary, icon: const Icon(Icons.refresh), label: Text(s['retry'])),
          if (summary != null)
            Row(
              children: [
                for (final (key, value, icon, color) in [
                  ('rvAvg', summary.average?.toStringAsFixed(1) ?? '—', Icons.star, Colors.amber),
                  ('rvTotal', '${summary.total}', Icons.people_outline, z.primary),
                  ('rvPositive', '${summary.positive}', Icons.sentiment_satisfied_alt, Colors.green),
                  ('rvNeutral', '${summary.neutral}', Icons.sentiment_neutral, Colors.orange),
                  ('rvNegative', '${summary.negative}', Icons.sentiment_dissatisfied, z.danger),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: ZSpace.sm),
                      child: ZCard(
                        child: Row(
                          children: [
                            Icon(icon, color: color),
                            const SizedBox(width: ZSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(value, style: t.titleLarge),
                                  Text(s[key], style: t.bodySmall),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _toolbar(Strings s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('rv-search'),
              controller: _search,
              maxLength: 120,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _applySearch(),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                hintText: s['rvSearch'],
                suffixIcon: IconButton(onPressed: _applySearch, icon: const Icon(Icons.search), tooltip: s['rvSearch']),
              ),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          PopupMenuButton<int>(
            key: const Key('rv-rating'),
            tooltip: s['rvRating'],
            onSelected: (value) {
              _rating = value == 0 ? null : value;
              _offset = 0;
              _load();
            },
            itemBuilder: (_) => [
              for (var i = 0; i <= 5; i++) PopupMenuItem(value: i, child: Text(i == 0 ? s['reviewsAll'] : '$i ★')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_desktop) Text('${s['rvRating']}  '),
                  if (_rating != null) Text('$_rating '),
                  const Icon(Icons.star, size: 18, color: Color(0xfff59e0b)),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _applySearch() {
    _query = _search.text.trim();
    _offset = 0;
    _load();
  }

  Widget _pager(Strings s) {
    final l = MaterialLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: Text('${_offset + 1}–${_offset + (_items?.length ?? 0)}')),
        IconButton(
          key: const Key('rv-prev'),
          tooltip: l.previousPageTooltip,
          onPressed: _offset == 0 || _loading || _busyId != null
              ? null
              : () {
                  _offset -= _size;
                  _load();
                },
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          key: const Key('rv-next'),
          tooltip: l.nextPageTooltip,
          onPressed: !_hasNext || _loading || _busyId != null
              ? null
              : () {
                  _offset += _size;
                  _load();
                },
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _table(Strings s, List<ControlReview> items) {
    Widget row(ControlReview? r) {
      final busy = _busyId != null;
      Widget cell(String text, int flex) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: r == null ? Theme.of(context).textTheme.labelLarge : null,
          ),
        ),
      );
      return InkWell(
        key: r == null ? null : Key('review-${r.id}'),
        onTap: r == null || busy ? null : () => _open(r),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              cell(r == null ? s['act_review'] : (r.comment ?? '—'), 5),
              cell(r == null ? s['ordersThService'] : '${r.serviceTitle}\n${r.partnerName}', 4),
              cell(r?.orderNumber ?? s['ordersThNumber'], 2),
              cell(r?.createdAt.split('T').first ?? s['catThCreated'], 2),
              cell(r == null ? s['rvRating'] : '${r.rating} ★', 2),
              Expanded(
                flex: 3,
                child: r == null
                    ? Text(s['ordersThStatus'])
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: ZStatusBadge(
                          kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
                          label: s[r.published ? 'rvPublished' : 'reviewsPending'],
                        ),
                      ),
              ),
              SizedBox(
                width: 100,
                child: r == null
                    ? null
                    : Row(
                        children: [
                          IconButton(
                            tooltip: s['rvDetails'],
                            onPressed: busy ? null : () => _open(r),
                            icon: const Icon(Icons.visibility_outlined),
                          ),
                          IconButton(
                            key: Key('review-${r.published ? 'unpublish' : 'publish'}-${r.id}'),
                            tooltip: s[r.published ? 'reviewUnpublish' : 'reviewPublish'],
                            onPressed: busy ? null : () => _setPublished(r, !r.published),
                            icon: Icon(r.published ? Icons.visibility_off_outlined : Icons.check_circle_outline),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const Key('reviews-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          child: Column(
            children: [
              row(null),
              for (final r in items) ...[const Divider(height: 1), row(r)],
            ],
          ),
        ),
      ],
    );
  }

  Widget _content(Strings s) {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 4; i++)
            const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 120)),
        ],
      );
    }
    final error = _error;
    if (error != null) {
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
    if (_desktop) return _table(s, items);
    return ListView.separated(
      key: const Key('reviews-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, index) => _card(s, items[index]),
    );
  }

  void _open(ControlReview r) {
    setState(() {
      _selected = r.id;
      _detail = null;
    });
  }

  void _back() => setState(() => _selected = null);

  Widget _details(Strings s, String id) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final items = _items ?? const <ControlReview>[];
    final index = items.indexWhere((r) => r.id == id);
    final busy = _busyId != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy) _back();
      },
      child: ListView(
        key: Key('rv-detail-$id'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: busy ? null : _back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(child: Text(s['rvDetails'], style: t.titleLarge)),
              if (items.length > 1) ...[
                IconButton(
                  tooltip: s['applicationPrevious'],
                  onPressed: busy || index <= 0 ? null : () => _open(items[index - 1]),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: s['applicationNext'],
                  onPressed: busy || index < 0 || index + 1 >= items.length ? null : () => _open(items[index + 1]),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ],
          ),
          const SizedBox(height: ZSpace.md),
          FutureBuilder<ControlReviewDetail>(
            future: _detail ??= widget.api.review(id),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 160);
              final error = snapshot.error;
              if (error is ControlApiException && error.forbidden) {
                return AccessDeniedScreen(onHome: widget.onGoHome, onSettings: widget.onGoSettings);
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return ZErrorState(
                  key: const Key('rv-detail-error'),
                  title: s['dirFailed'],
                  message: s['rvDetails'],
                  retryLabel: s['retry'],
                  onRetry: () => setState(() => _detail = null),
                );
              }
              final d = snapshot.requireData;
              final r = d.review;
              final review = ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: ZSpace.md,
                      runSpacing: ZSpace.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const CircleAvatar(child: Icon(Icons.person_outline)),
                        Text(r.orderNumber, style: t.titleMedium),
                        ZStatusBadge(
                          kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
                          label: s[r.published ? 'rvPublished' : 'reviewsPending'],
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (var i = 1; i <= 5; i++)
                              Icon(
                                i <= r.rating ? Icons.star : Icons.star_border,
                                color: const Color(0xfff59e0b),
                                size: 21,
                              ),
                            Text('  ${r.rating}/5', style: t.titleMedium),
                          ],
                        ),
                        Text(r.createdAt.split('T').first, style: t.bodyMedium?.copyWith(color: z.muted)),
                      ],
                    ),
                    if ((r.comment ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                        child: Text(r.comment!, style: t.bodyLarge),
                      ),
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      children: [
                        for (final label in [
                          if (r.punctual) 'reviewCriteriaPunctual',
                          if (r.quality) 'reviewCriteriaQuality',
                          if (r.tidy) 'reviewCriteriaTidy',
                        ])
                          Chip(avatar: const Icon(Icons.check, size: 16), label: Text(s[label])),
                      ],
                    ),
                    if (d.photos.isNotEmpty)
                      EvidencePhotos(
                        key: ValueKey('review-photos-${r.id}'),
                        load: () async => [
                          for (final p in d.photos)
                            EvidencePhoto(id: p.id, kindLabel: s['rvPhotos'], sizeBytes: p.sizeBytes),
                        ],
                        viewUrl: (photoId) => widget.api.photoViewUrl(r.id, photoId),
                        title: s['rvPhotos'],
                        emptyText: s['photosEmpty'],
                        errorText: s['photosError'],
                        retryLabel: s['retry'],
                        viewFailedText: s['photoViewFailed'],
                        closeLabel: s['close'],
                      ),
                    const Divider(height: 32),
                    Wrap(
                      spacing: ZSpace.lg,
                      runSpacing: ZSpace.md,
                      children: [
                        for (final (label, value) in [
                          ('ordersThService', r.serviceTitle),
                          ('spThCompany', r.partnerName),
                          ('ordersThStatus', orderStatusLabel(s, d.orderStatus)),
                          ('ordersThTime', formatWhen(s.lang, d.slot)),
                          ('odAddress', d.address),
                        ])
                          if (value.isNotEmpty)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s[label], style: t.bodySmall?.copyWith(color: z.muted)),
                                Text(value, style: t.titleSmall),
                              ],
                            ),
                      ],
                    ),
                  ],
                ),
              );
              final moderation = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ZCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(s['rvModeration'], style: t.titleMedium),
                        const SizedBox(height: ZSpace.md),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ZStatusBadge(
                            kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
                            label: s[r.published ? 'reviewsPublishedFilter' : 'reviewsPending'],
                          ),
                        ),
                        const SizedBox(height: ZSpace.md),
                        OutlinedButton.icon(
                          key: const Key('rv-toggle'),
                          onPressed: busy ? null : () => _setPublished(r, !r.published),
                          icon: Icon(r.published ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          label: Text(s[r.published ? 'reviewUnpublish' : 'reviewPublish']),
                        ),
                      ],
                    ),
                  ),
                  if (d.history.isNotEmpty) ...[
                    const SizedBox(height: ZSpace.md),
                    ZCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['rvHistory'], style: t.titleMedium),
                          for (final change in d.history)
                            Padding(
                              padding: const EdgeInsets.only(top: ZSpace.md),
                              child: Wrap(
                                spacing: ZSpace.sm,
                                children: [
                                  Icon(Icons.circle, size: 12, color: z.primary),
                                  Text(s[change.published ? 'rvPublished' : 'rvHidden']),
                                  Text(formatWhen(s.lang, change.at), style: t.bodySmall?.copyWith(color: z.muted)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
              return LayoutBuilder(
                builder: (context, c) {
                  if (c.maxWidth < 850 || MediaQuery.textScalerOf(context).scale(14) > 20) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        review,
                        const SizedBox(height: ZSpace.md),
                        moderation,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: review),
                      const SizedBox(width: ZSpace.md),
                      Expanded(flex: 3, child: moderation),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _card(Strings s, ControlReview r) {
    final t = Theme.of(context).textTheme;
    final busy = _busyId != null;
    final criteria = [
      if (r.punctual) s['reviewCriteriaPunctual'],
      if (r.quality) s['reviewCriteriaQuality'],
      if (r.tidy) s['reviewCriteriaTidy'],
    ];
    return ZCard(
      key: Key('review-${r.id}'),
      onTap: busy ? null : () => _open(r),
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
                    Text(
                      '${r.partnerName} · ${r.orderNumber}',
                      style: t.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                  Chip(avatar: const Icon(Icons.check, size: 14), label: Text(c), visualDensity: VisualDensity.compact),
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
