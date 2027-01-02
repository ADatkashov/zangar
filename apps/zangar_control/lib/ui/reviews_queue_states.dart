part of 'reviews_queue_view.dart';

/// The filter by moderation state: its chips and what is said when the server does not tell the states apart.
extension _ReviewsQueueStates on _ReviewsQueueViewState {
  bool get _unpublishedOnly => _filter == ReviewState.pending || _filter == ReviewState.hidden;

  List<(ReviewState?, String, String)> _filters(Strings s) => [
    (null, 'reviews-filter-all', s['reviewsAll']),
    (ReviewState.pending, 'reviews-filter-pending', s['reviewsPending']),
    (ReviewState.hidden, 'reviews-filter-hidden', pq(context, 'hidden')),
    (ReviewState.published, 'reviews-filter-published', s['reviewsPublishedFilter']),
  ];

  /// The chip of frame 127:246153 that keeps the queue to the reviews waiting for a decision.
  List<Widget> _wideChips() => [
    V31Chip(
      key: const Key('reviews-filter-pending'),
      label: [ModStrings.of(context)['notPublishedFilter'], if (_filter == ReviewState.pending && _pending != null) '$_pending'].join(' · '),
      active: _filter == ReviewState.pending,
      trailing: _filter == ReviewState.pending ? Icons.close : null,
      onTap: _busyId != null ? null : () => _setFilter(_filter == ReviewState.pending ? null : ReviewState.pending),
    ),
    // The frame draws no such chip here: it only shows what a narrower layout left chosen, and clears it.
    if (_filter == ReviewState.hidden)
      V31Chip(
        key: const Key('reviews-filter-hidden'),
        label: pq(context, 'hidden'),
        active: true,
        trailing: Icons.close,
        onTap: _busyId != null ? null : () => _setFilter(null),
      ),
  ];

  /// Says what is on screen when the server cannot tell pending from hidden reviews.
  List<Widget> _stateNote() => [
    if (!_loading && _stateUnknown && _filter != null && _filter != ReviewState.published)
      Padding(
        key: const Key('reviews-state-unknown'),
        padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.xs, ZSpace.lg, 0),
        child: Text(
          pq(context, _filter == ReviewState.hidden ? 'hiddenUnknown' : 'pendingUnknown'),
          style: ZV31Text.caption.copyWith(color: v31Of(context).inkMuted),
        ),
      ),
  ];
}
