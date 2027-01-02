import '../admin/access_scope.dart';
import '../admin/access.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../net/server_caps.dart';
import '../partners/partners_api.dart';
import '../reviews/reviews_api.dart';
import '../reviews/review_insights_api.dart';
import 'access_denied_screen.dart';
import 'admins/operator_dialogs.dart' show showReasonDialog;
import 'localization/wire_strings.dart';
import 'review_replies_section.dart';
import 'review_card.dart';
import 'review_pager.dart';
import 'review_toolbar.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'phone_queue.dart';
import 'review_range_button.dart';
import 'review_detail_view.dart';
import 'review_phone_record.dart';
import 'review_summary_strip.dart';
import 'review_table.dart';
import 'review_record.dart';
import 'review_v31_parts.dart';
import 'strings.dart';
import '../realtime/live.dart';
import '../shell/control_phone_bar.dart';
import '../shell/phone_sub_page.dart';

part 'reviews_queue_data.dart';
part 'reviews_queue_phone.dart';

/// Reviews moderation queue (slots 076-080): filter by publication state, read the
/// review with its order context, publish or revoke public inclusion.
class ReviewsQueueView extends StatefulWidget {
  const ReviewsQueueView({
    super.key,
    required this.api,
    this.onGoHome,
    this.onGoSettings,
    this.insights,
    this.partners,
    this.specialistId,
    this.offerId,
    this.onComplaints,
  });

  /// The complaints view of the section; on a phone it is reached from the queue's own chip row.
  final VoidCallback? onComplaints;

  /// With the insights client the queue also asks for an optional moderation reason and shows the reply thread.
  final ReviewInsightsApi? insights;

  /// Fills the company filter of the wide queue.
  final PartnersApi? partners;

  /// Narrow the queue to one specialist or one service.
  final String? specialistId;
  final String? offerId;
  final ReviewsApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<ReviewsQueueView> createState() => _ReviewsQueueViewState();
}

class _ReviewsQueueViewState extends State<ReviewsQueueView> with _ReviewsQueueData {
  String? _busyId;

  /// The row shown in the middle column of the wide screen.
  String? _pick;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool? _phone;

  /// Reviews not published, for the count of the queue chip.
  int? _pending;

  /// The queue opens on the reviews waiting for a decision (Figma 127:246153, 127:252123).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final phone = phoneQueue(context);
    if (phone == _phone) return;
    final first = _phone == null;
    _phone = phone;
    // The phone frame has no search or filters: what was chosen on a wider screen does not narrow it unseen.
    final narrowed = phone && (_filter == null || _query.isNotEmpty || _rating != null || _range != null || _partner != null);
    if (narrowed) {
      _search.clear();
      _query = '';
      _rating = null;
      _range = null;
      _partner = null;
      _offset = 0;
    }
    if (first) {
      _filter = false;
      _loadSummary();
      _load();
      _loadCompanies();
    } else if (narrowed) {
      _filter ??= false;
      _load();
    }
    _loadPending();
  }

  Future<void> _loadPending() async {
    await silently(() => widget.api.list(published: false), (items) {
      if (mounted) setState(() => _pending = items.length);
    });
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
      if (mounted) await _loadPending();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.reviews,
    onRefresh: () async {
      await _refreshLive();
      await _loadPending();
    },
    child: _screen(context),
  );

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final error = _error;
    if (!_loading && error is ControlApiException && error.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    final selected = _selected;
    if (_phone == true) _reportPage(selected);
    if (selected != null) return _details(s, selected);
    return LayoutBuilder(
      builder: (context, box) => _phone == true
          ? _phoneQueue(s)
          : v31Wide(context, box) && box.maxHeight >= 560
          ? _wide(s)
          : _narrow(s),
    );
  }

  List<(bool?, String, String)> get _filters => [
    (null, 'reviews-filter-all', 'reviewsAll'),
    (false, 'reviews-filter-pending', 'reviewsPending'),
    (true, 'reviews-filter-published', 'reviewsPublishedFilter'),
  ];

  void _setFilter(bool? value) {
    _offset = 0;
    _filter = value;
    _load();
  }

  Widget _refreshButton(Strings s) => IconButton(
    key: const Key('reviews-refresh'),
    onPressed: _loading || _busyId != null
        ? null
        : () {
            _loadSummary();
            _load();
          },
    icon: const Icon(Icons.refresh),
    tooltip: s['refresh'],
  );

  Widget _toolbar({bool wide = false, List<Widget> leading = const [], String? periodLabel}) => ReviewToolbar(
    controller: _search,
    onSearch: _applySearch,
    range: _range,
    onRange: (r) {
      _range = r;
      _offset = 0;
      _load();
    },
    rating: _rating,
    onRating: (value) {
      _rating = value == 0 ? null : value;
      _offset = 0;
      _load();
    },
    companies: _companies,
    company: _partner,
    onCompany: (value) {
      _partner = value.isEmpty ? null : value;
      _offset = 0;
      _load();
    },
    wide: wide,
    leading: leading,
    periodLabel: periodLabel,
  );

  Widget? _pager() => (_items ?? []).isNotEmpty && (_offset > 0 || _hasNext)
      ? ReviewPager(
          from: _offset + 1,
          to: _offset + (_items?.length ?? 0),
          canPrev: _offset != 0 && !_loading && _busyId == null,
          canNext: _hasNext && !_loading && _busyId == null,
          onPrev: () {
            _offset -= _queueSize;
            _load();
          },
          onNext: () {
            _offset += _queueSize;
            _load();
          },
        )
      : null;

  Widget _narrow(Strings s) => Column(
    key: const Key('reviews-body'),
    children: [
      _dashboard(s),
      SafeArea(
        bottom: false,
        child: SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
            children: [
              for (final (value, key, labelKey) in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.xs),
                  child: ChoiceChip(
                    key: Key(key),
                    label: Text(s[labelKey]),
                    selected: _filter == value,
                    onSelected: _busyId != null ? null : (_) => _setFilter(value),
                  ),
                ),
              _refreshButton(s),
            ],
          ),
        ),
      ),
      _toolbar(),
      Expanded(child: _content(s)),
      ?_pager(),
    ],
  );

  Widget _wide(Strings s) {
    final items = _items ?? const <ControlReview>[];
    return Column(
      key: const Key('reviews-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toolbar(
          wide: true,
          periodLabel: ModStrings.of(context)['period'],
          leading: [
            V31Chip(
              key: const Key('reviews-filter-pending'),
              label: [ModStrings.of(context)['notPublishedFilter'], if (_filter == false && _pending != null) '$_pending'].join(' · '),
              active: _filter == false,
              trailing: _filter == false ? Icons.close : null,
              onTap: _busyId != null ? null : () => _setFilter(_filter == false ? null : false),
            ),
          ],
        ),
        Expanded(child: _loading || _error != null || items.isEmpty ? _emptyWorkspace(s) : _workspace(items)),
      ],
    );
  }

  Widget _workspace(List<ControlReview> items) {
    final index = items.indexWhere((r) => r.id == _pick);
    final current = index < 0 ? 0 : index;
    final review = items[current];
    return ReviewWorkspace(
      api: widget.api,
      insights: widget.insights,
      review: review,
      version: _liveVersion,
      busy: _busyId != null,
      publishKey: Key('review-${review.published ? 'unpublish' : 'publish'}-${review.id}'),
      onToggle: (r) => _setPublished(r, !r.published),
      onNext: current + 1 < items.length ? () => setState(() => _pick = items[current + 1].id) : null,
      queue: ReviewTable(
        items: items,
        selected: review.id,
        onSelect: (r) => setState(() => _pick = r.id),
        footer: _pager(),
      ),
    );
  }

  /// Loading, failure and empty keep the queue's frame.
  Widget _emptyWorkspace(Strings s) => Padding(
    padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.md, ZSpace.lg, ZSpace.lg),
    child: V31Pane(child: _content(s)),
  );

  void _applySearch() {
    _query = _search.text.trim();
    _offset = 0;
    _load();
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
    if (_phone == true) {
      return ListView(
        key: const Key('reviews-list'),
        children: [
          for (final r in items)
            phoneReviewRow(
              context,
              r,
              key: Key('review-${r.id}'),
              state: _filter == false
                  ? null
                  : (r.published ? ModStrings.of(context)['published'] : ModStrings.of(context)['notPublished']),
              onTap: () => _open(r),
            ),
        ],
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
        onToggle: AccessScope.can(context, Perm.disputesResolve) ? _setPublished : null,
      ),
    );
  }

  /// Order number of the open review: the list under it can be read again without it.
  String _openNumber = '';

  void _open(ControlReview r) {
    setState(() {
      _openNumber = r.orderNumber;
      _selected = r.id;
      _detail = null;
    });
  }

  void _back() {
    if (_busyId == null) setState(() => _selected = null);
  }

  String _openTitle() => pq(context, 'reviewTitle').replaceFirst('{n}', _openNumber);

  /// The phone shell gives the open review its back bar, titled by the order number (Figma 127:252166).
  void _reportPage(String? selected) {
    // A tear-off compares equal from one build to the next, so the shell is told once.
    PhoneSubPageSlot.report(context, PhoneSubPageSlot.maybeOf(context), selected == null ? null : (title: _openTitle(), onBack: _back));
  }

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
          final loaded = snapshot.connectionState == ConnectionState.done && snapshot.hasData
              ? snapshot.requireData
              : null;
          final error = snapshot.error;
          final phone = _phone == true;
          final mayToggle = loaded != null && AccessScope.can(context, Perm.disputesResolve);
          final toggle = mayToggle ? () => _setPublished(loaded.review, !loaded.review.published) : null;
          Widget body;
          if (snapshot.connectionState != ConnectionState.done) {
            body = const ZSkeleton(height: 160);
          } else if (error is ControlApiException && error.forbidden) {
            body = AccessDeniedScreen(onHome: widget.onGoHome, onSettings: widget.onGoSettings);
          } else if (loaded == null) {
            body = ZErrorState(
              key: const Key('rv-detail-error'),
              title: s['dirFailed'],
              message: s['rvDetails'],
              retryLabel: s['retry'],
              onRetry: () => setState(() => _detail = null),
            );
          } else if (phone) {
            body = ReviewPhoneRecord(
              key: ValueKey('rv-phone-$id'),
              api: widget.api,
              insights: widget.insights,
              detail: loaded,
              busy: busy,
              onToggle: toggle,
              onDecided: () {
                setState(() => _detail = null);
                _load();
                _loadPending();
              },
            );
          } else {
            body = ReviewDetailBody(detail: loaded, busy: busy, onToggle: toggle, photoViewUrl: widget.api.photoViewUrl);
          }
          if (phone) {
            final z = Theme.of(context);
            final list = ListView(key: Key('rv-detail-$id'), padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [body]);
            // Under the phone shell the bar and Back are the shell's; on its own the page draws them.
            if (PhoneSubPageSlot.maybeOf(context) != null) return list;
            return Scaffold(
              backgroundColor: z.scaffoldBackgroundColor,
              appBar: controlPhoneBackBar(context, title: _openTitle(), onBack: _back),
              body: list,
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
                onPrevious: items.length > 1 && index > 0 ? () => _open(items[index - 1]) : null,
                onNext: items.length > 1 && index >= 0 && index + 1 < items.length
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
