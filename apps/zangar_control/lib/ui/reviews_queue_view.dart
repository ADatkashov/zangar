import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../reviews/reviews_api.dart';
import '../reviews/review_insights_api.dart';
import 'access_denied_screen.dart';
import 'admins/operator_dialogs.dart' show showReasonDialog;
import 'localization/wire_strings.dart';
import 'review_replies_section.dart';
import 'review_card.dart';
import 'review_range_button.dart';
import 'review_detail_view.dart';
import 'review_summary_strip.dart';
import 'review_table.dart';
import 'strings.dart';

/// Reviews moderation queue (slots 076-080): filter by publication state, read the
/// review with its order context, publish or revoke public inclusion.
class ReviewsQueueView extends StatefulWidget {
  const ReviewsQueueView({
    super.key,
    required this.api,
    this.onGoHome,
    this.onGoSettings,
    this.insights,
    this.specialistId,
    this.offerId,
  });

  /// With the insights client the queue also asks for an optional moderation reason and shows the reply thread.
  final ReviewInsightsApi? insights;

  /// Narrow the queue to one specialist or one service.
  final String? specialistId;
  final String? offerId;
  final ReviewsApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<ReviewsQueueView> createState() => _ReviewsQueueViewState();
}

class _ReviewsQueueViewState extends State<ReviewsQueueView> {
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
  DateTimeRange? _range;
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
        from: reviewRangeFrom(_range),
        to: reviewRangeTo(_range),
        specialistId: widget.specialistId,
        offerId: widget.offerId,
        limit: _size + 1,
        offset: _offset,
      );
      if (mounted &&
          generation == _generation &&
          items.isEmpty &&
          _offset > 0) {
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
    String? reason;
    if (widget.insights != null) {
      final w = WireStrings.of(context);
      reason = await showReasonDialog(
        context,
        title: published ? w['rvReasonPublish'] : w['rvReasonHide'],
        body: review.serviceTitle,
        confirm: published ? s['reviewPublish'] : s['reviewUnpublish'],
        label: w['rvReason'],
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busyId = review.id);
    try {
      await widget.api.setPublished(review.id, published, reason: reason);
      if (!mounted) return;
      setState(() {
        _selected = null;
        _detail = null;
      });
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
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
      return AccessDeniedScreen(
        key: const Key('forbidden'),
        onHome: widget.onGoHome,
        onSettings: widget.onGoSettings,
      );
    }
    final selected = _selected;
    if (selected != null) return _details(s, selected);
    return Column(
      key: const Key('reviews-body'),
      children: [
        _dashboard(s),
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.xs,
              ),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ZSpace.md,
        _desktop ? ZSpace.md : ZSpace.sm,
        ZSpace.md,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_desktop) ...[
            Wrap(
              spacing: ZSpace.md,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s['rvAll'], style: t.titleLarge),
                if (summary != null)
                  ZStatusBadge(
                    kind: ZStatusKind.neutral,
                    label: '${s['rvTotal']} \u00b7 ${summary.total}',
                  ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_summaryFailed)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('rv-summary-retry'),
                onPressed: _loadSummary,
                icon: const Icon(Icons.refresh),
                label: Text(s['retry']),
              ),
            ),
          if (summary != null)
            ReviewSummaryStrip(summary: summary, wide: _desktop),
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
                suffixIcon: IconButton(
                  onPressed: _applySearch,
                  icon: const Icon(Icons.search),
                  tooltip: s['rvSearch'],
                ),
              ),
            ),
          ),
          ReviewRangeButton(
            range: _range,
            onChanged: (r) {
              _range = r;
              _offset = 0;
              _load();
            },
          ),
          PopupMenuButton<int>(
            key: const Key('rv-rating'),
            tooltip: s['rvRating'],
            onSelected: (value) {
              _rating = value == 0 ? null : value;
              _offset = 0;
              _load();
            },
            itemBuilder: (_) => [
              for (var i = 0; i <= 5; i++)
                PopupMenuItem(
                  value: i,
                  child: Text(i == 0 ? s['reviewsAll'] : '$i ★'),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_desktop) Text('${s['rvRating']}  '),
                  Text(
                    _rating == null ? '${s['reviewsAll']} ' : '$_rating ',
                    key: const Key('rv-rating-label'),
                  ),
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
        Flexible(
          child: Text('${_offset + 1}–${_offset + (_items?.length ?? 0)}'),
        ),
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

  Widget _content(Strings s) {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 4; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: ZSkeleton(height: 120),
            ),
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
      return ZEmptyState(
        key: const Key('reviews-empty'),
        title: s['reviewsEmpty'],
      );
    }
    if (_desktop) {
      return ReviewTable(
        items: items,
        busy: _busyId != null,
        onOpen: _open,
        onToggle: _setPublished,
      );
    }
    return ListView.separated(
      key: const Key('reviews-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, index) => ReviewCard(
        review: items[index],
        busy: _busyId != null,
        onOpen: _open,
        onToggle: _setPublished,
      ),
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
    final items = _items ?? const <ControlReview>[];
    final index = items.indexWhere((r) => r.id == id);
    final busy = _busyId != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy) _back();
      },
      child: FutureBuilder<ControlReviewDetail>(
        future: _detail ??= widget.api.review(id),
        builder: (context, snapshot) {
          final loaded =
              snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData
              ? snapshot.requireData
              : null;
          final error = snapshot.error;
          Widget body;
          if (snapshot.connectionState != ConnectionState.done) {
            body = const ZSkeleton(height: 160);
          } else if (error is ControlApiException && error.forbidden) {
            body = AccessDeniedScreen(
              onHome: widget.onGoHome,
              onSettings: widget.onGoSettings,
            );
          } else if (loaded == null) {
            body = ZErrorState(
              key: const Key('rv-detail-error'),
              title: s['dirFailed'],
              message: s['rvDetails'],
              retryLabel: s['retry'],
              onRetry: () => setState(() => _detail = null),
            );
          } else {
            body = ReviewDetailBody(
              detail: loaded,
              busy: busy,
              onToggle: () =>
                  _setPublished(loaded.review, !loaded.review.published),
              photoViewUrl: widget.api.photoViewUrl,
            );
          }
          return ListView(
            key: Key('rv-detail-$id'),
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ReviewDetailHeader(
                detail: loaded,
                busy: busy,
                onBack: _back,
                onPrevious: items.length > 1 && index > 0
                    ? () => _open(items[index - 1])
                    : null,
                onNext:
                    items.length > 1 && index >= 0 && index + 1 < items.length
                    ? () => _open(items[index + 1])
                    : null,
              ),
              const SizedBox(height: ZSpace.md),
              body,
              if (widget.insights != null && loaded != null) ReviewRepliesSection(api: widget.insights!, reviewId: id),
            ],
          );
        },
      ),
    );
  }
}
