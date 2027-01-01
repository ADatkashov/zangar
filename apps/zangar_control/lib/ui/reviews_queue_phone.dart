part of 'reviews_queue_view.dart';

/// The phone composition of the queue and the rating summary it shares with the wider layouts.
extension _ReviewsQueuePhone on _ReviewsQueueViewState {
  /// `Не опубликованы · N`, complaints and published over flat rows. Every review, the analytics, the rating summary,
  /// the search and the filters sit in the sheet.
  Widget _phoneQueue(Strings s) => Column(
    key: const Key('reviews-body'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QueueChips(
        end: [
          QueueMoreChip(active: _query.isNotEmpty || _rating != null || _range != null, onTap: () => _openSheet(s)),
        ],
        children: [
          QueueChip(
            key: const Key('reviews-filter-pending'),
            label: pq(context, 'unpublished').replaceFirst(
              '{n}',
              _pending == null ? '—' : (_pending! >= ServerCaps.reviews ? '${ServerCaps.reviews}+' : '$_pending'),
            ),
            selected: _filter == false,
            onTap: () => _setFilter(false),
          ),
          if (widget.onComplaints != null)
            QueueChip(
              key: const Key('reviews-complaints'),
              label: pq(context, 'complaints'),
              onTap: widget.onComplaints!,
            ),
          QueueChip(
            key: const Key('reviews-filter-published'),
            label: pq(context, 'published'),
            selected: _filter == true,
            onTap: () => _setFilter(true),
          ),
          if (_filter == null)
            QueueChip(
              label: pq(context, 'all'),
              selected: true,
              onTap: () => _setFilter(false),
              onClear: () => _setFilter(false),
            ),
        ],
      ),
      Expanded(child: _content(s)),
      ?_pager(),
    ],
  );

  Future<void> _openSheet(Strings s) => showQueueSheet(context, (sheet, rebuild) {
    void close() => Navigator.of(sheet).pop();
    return [
      _summaryBlock(false, after: rebuild),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          QueueChip(
            key: const Key('reviews-filter-all'),
            label: s['reviewsAll'],
            selected: _filter == null,
            onTap: () {
              _setFilter(null);
              close();
            },
          ),
          if (widget.onAnalytics != null)
            QueueChip(
              key: const Key('reviews-analytics'),
              label: pq(context, 'analytics'),
              onTap: () {
                close();
                widget.onAnalytics!();
              },
            ),
          _refreshButton(s, after: close),
        ],
      ),
      // The wrapping layout: the one-row phone toolbar does not fit at large text.
      _toolbar(wide: true, periodLabel: ModStrings.of(context)['period'], after: rebuild, afterSearch: close),
    ];
  });

  Widget _summaryBlock(bool wide, {VoidCallback? after}) {
    final summary = _summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_summaryFailed)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('rv-summary-retry'),
              onPressed: () async {
                await _loadSummary();
                after?.call();
              },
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
