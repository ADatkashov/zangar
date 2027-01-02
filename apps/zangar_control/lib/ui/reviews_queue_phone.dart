part of 'reviews_queue_view.dart';

/// The phone composition of the queue, and the rating summary of the narrow non-phone layout.
extension _ReviewsQueuePhone on _ReviewsQueueViewState {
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

  /// `На модерации · N`, complaints and hidden over flat rows, as the frame has them; the published reviews follow,
  /// so that one of them can still be found and hidden.
  Widget _phoneQueue(Strings s) => Column(
    key: const Key('reviews-body'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QueueChips(
        children: [
          QueueChip(
            key: const Key('reviews-filter-pending'),
            label: pq(
              context,
              'onModeration',
            ).replaceFirst('{n}', _pending == null ? '—' : (_pending! >= ServerCaps.reviews ? '${ServerCaps.reviews}+' : '$_pending')),
            selected: _filter == ReviewState.pending,
            onTap: () => _setFilter(ReviewState.pending),
          ),
          if (widget.onComplaints != null) QueueChip(key: const Key('reviews-complaints'), label: pq(context, 'complaints'), onTap: widget.onComplaints!),
          QueueChip(
            key: const Key('reviews-filter-hidden'),
            label: pq(context, 'hidden'),
            selected: _filter == ReviewState.hidden,
            onTap: () => _setFilter(ReviewState.hidden),
          ),
          QueueChip(
            key: const Key('reviews-filter-published'),
            label: pq(context, 'published'),
            selected: _filter == ReviewState.published,
            onTap: () => _setFilter(ReviewState.published),
          ),
        ],
      ),
      ..._stateNote(),
      Expanded(child: _content(s)),
      ?_pager(),
    ],
  );

  Widget _summaryBlock(bool wide) {
    final summary = _summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_summaryFailed)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('rv-summary-retry'),
              onPressed: _loadSummary,
              icon: const Icon(Icons.refresh),
              label: Text(Strings.of(context)['retry']),
            ),
          ),
        if (summary != null) ReviewSummaryStrip(summary: summary, wide: wide),
      ],
    );
  }

  Widget _dashboard(Strings s) {
    // The hero scrolls within a bound so a short screen or large text keeps the list reachable.
    final cap = MediaQuery.sizeOf(context).height * 0.36;
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: cap),
        child: SingleChildScrollView(child: _summaryBlock(false)),
      ),
    );
  }
}
