part of 'reviews_queue_view.dart';

const _queueSize = 10;

/// What the queue reads from the server, on the operator's request and on a live signal.
mixin _ReviewsQueueData on State<ReviewsQueueView> {
  ReviewState? _filter; // null = every review
  List<ControlReview>? _items;
  Object? _error;
  bool _loading = true;
  String? _selected;
  Future<ControlReviewDetail>? _detail;
  int _generation = 0;
  String _query = '';
  int? _rating;
  String? _partner;

  /// Companies of the filter; stays empty, and the filter hidden, when the list cannot be read.
  Map<String, String> _companies = const {};

  Future<void> _loadCompanies() async {
    final partners = widget.partners;
    if (partners == null) return;
    await silently(partners.partners, (items) {
      if (mounted) setState(() => _companies = {for (final p in items) p.id: p.tradeName ?? p.name});
    });
  }

  DateTimeRange? _range;
  int _offset = 0;

  /// Bumped by a live signal so the open review of the wide screen is read again.
  int _liveVersion = 0;
  bool _hasNext = false;
  ReviewSummary? _summary;
  bool _summaryFailed = false;
  int _summaryGeneration = 0;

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

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _items = null;
      _error = null;
    });
    try {
      final items = await _read();
      if (mounted && generation == _generation && items.isEmpty && _offset > 0) {
        _offset = 0;
        await _load();
        return;
      }
      if (mounted && generation == _generation) {
        setState(() {
          _hasNext = items.length > _queueSize;
          _items = items.take(_queueSize).toList();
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

  /// The last read asked for pending or hidden reviews and the rows do not say which they are (an older server).
  bool _stateUnknown = false;

  Future<List<ControlReview>> _read() async {
    final filter = _filter;
    final items = await _request(filter);
    final unknown = filter != null && filter != ReviewState.published && items.any((r) => r.state == null);
    if (filter == _filter) _stateUnknown = unknown;
    // Such a server returns every unpublished review: none of them is known to be hidden.
    return unknown && filter == ReviewState.hidden ? const [] : items;
  }

  Future<List<ControlReview>> _request(ReviewState? filter) => widget.api.list(
    published: filter == null ? null : filter == ReviewState.published,
    state: filter,
    q: _query,
    rating: _rating,
    from: reviewRangeFrom(_range),
    to: reviewRangeTo(_range),
    specialistId: widget.specialistId,
    offerId: widget.offerId,
    partnerId: _partner,
    limit: _queueSize + 1,
    offset: _offset,
  );

  /// The same page, counters and open review again; filters, page and selection stay.
  Future<void> _refreshLive() async {
    if (_loading) return;
    final generation = _generation;
    final selected = _selected;
    await Future.wait([
      silently(widget.api.summary, (summary) {
        if (mounted) {
          setState(() {
            _summary = summary;
            _summaryFailed = false;
          });
        }
      }),
      silently(_read, (items) {
        if (!mounted || generation != _generation) return;
        if (items.isEmpty && _offset > 0) {
          _offset = 0;
          unawaited(_load());
          return;
        }
        setState(() {
          _hasNext = items.length > _queueSize;
          _items = items.take(_queueSize).toList();
          _error = null;
          _liveVersion++;
        });
      }),
      if (selected != null)
        silently(() => widget.api.review(selected), (detail) {
          if (mounted && selected == _selected) {
            setState(() {
              _detail = SynchronousFuture(detail);
            });
          }
        }),
    ]);
  }
}
