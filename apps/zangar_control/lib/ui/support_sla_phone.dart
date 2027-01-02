part of 'support_sla_queue.dart';

/// The phone composition of the support queue.
extension _SupportSlaPhone on _SupportSlaQueueState {
  /// Figma 127:251977: open, mine and overdue chips over flat rows. The other segments, the priority, the search and
  /// the SLA figures sit in the sheet; a segment picked there shows as its own chip until it is cleared.
  Widget _phone(BuildContext context, Strings s) {
    final state = _state(s);
    final c = _first?.counts;
    String counted(String label, int? n) => n == null ? label : '$label · $n';
    final other = switch (_segment) {
      'unassigned' => counted(s['supSlaUnassigned'], c?.unassigned),
      'answered' => counted(s['supSlaAnswered'], c?.answered),
      'all' => counted(s['supSegAll'], c == null ? null : c.open + c.answered),
      _ => null,
    };
    final chips = QueueChips(
      // Frame 127:251977 draws the sheet as a labelled chip under the segments.
      end: [
        v31Scope(
          (_) => ZV31Chip(
            key: const Key('queue-more'),
            label: pq(context, 'filters'),
            icon: ZV31Glyph.filter,
            selected: _priority != null || _query.isNotEmpty,
            onTap: () => _openSheet(context, s),
          ),
        ),
      ],
      children: [
        QueueChip(
          key: const Key('sup-seg-open'),
          label: counted(dv(context, 'open'), c?.open),
          selected: _segment == 'open',
          onTap: () => _select('open'),
        ),
        QueueChip(
          key: const Key('sup-seg-mine'),
          label: pq(context, 'mine'),
          selected: _segment == 'mine',
          onTap: () => _select('mine'),
        ),
        QueueChip(
          key: const Key('sup-seg-overdue'),
          label: counted(pq(context, 'overdueMany'), c?.overdue),
          selected: _segment == 'overdue',
          onTap: () => _select('overdue'),
        ),
        if (other != null)
          QueueChip(
            key: Key('sup-active-$_segment'),
            label: other,
            selected: true,
            onTap: () => _select('open'),
            onClear: () => _select('open'),
          ),
      ],
    );
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        await _loadStats();
      },
      child: ListView(
        key: const Key('support-sla-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [chips, if (state != null) state else ..._rows(context, s, wide: false, phone: true)],
      ),
    );
  }

  Future<void> _openSheet(BuildContext context, Strings s) => showQueueSheet(context, (sheet, rebuild) {
    final c = _first?.counts;
    String counted(String label, int? n) => n == null ? label : '$label · $n';
    return [
      _searchField(s),
      const SizedBox(height: 8),
      if (widget.switcher case final other?) Align(alignment: AlignmentDirectional.centerStart, child: other),
      Wrap(
        spacing: 8,
        children: [
          for (final (id, label, count) in [
            ('unassigned', s['supSlaUnassigned'], c?.unassigned),
            ('answered', s['supSlaAnswered'], c?.answered),
            ('all', s['supSegAll'], c == null ? null : c.open + c.answered),
          ])
            V31Pill(
              key: Key('sup-seg-$id'),
              label: counted(label, count),
              selected: _segment == id,
              onTap: () {
                _select(id);
                Navigator.of(sheet).pop();
              },
            ),
          V31Pill(
            key: const Key('sup-filters-toggle'),
            label: _priority == null ? dv(context, 'priority') : priorityLabel(s, _priority!),
            selected: _priority != null,
            chevron: true,
            onTap: () {
              _togglePriority();
              rebuild();
            },
          ),
        ],
      ),
      if (_moreOpen) ...[const SizedBox(height: 8), _priorityPanel(s, onChanged: rebuild)],
    ];
  });

  /// The count under the rows; the phone frame draws none under a complete list.
  Widget _shownLine(BuildContext context, Strings s) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Text(
      '${s['supShown']}: ${_items.length} / $_total',
      key: const Key('support-shown'),
      style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
    ),
  );

  Widget _searchField(Strings s) => TextField(
    key: const Key('support-search'),
    controller: _search,
    textInputAction: TextInputAction.search,
    onSubmitted: (v) {
      _query = v;
      _load();
    },
    decoration: InputDecoration(
      hintText: s['supSearchHint'],
      prefixIcon: const Icon(Icons.search, size: 18),
      isDense: true,
      constraints: const BoxConstraints(maxHeight: 48),
    ),
  );

  /// `Заказ №… · высокий`, the deadline tag, the question and its state; the assignee stays visible when there is one.
  Widget _phoneRow(BuildContext context, Strings s, SupportQueueItem i, VoidCallback onTap) {
    final order = i.orderNumber ?? '';
    final head = order.isEmpty ? categoryLabel(s, i.category) : '${pq(context, 'order')} №$order';
    final assignee = i.assigneeName ?? i.assigneeSubject;
    final minutes = i.minutesLeft;
    return V31QueueItem(
      key: Key('support-${i.id}'),
      onTap: onTap,
      over: '$head · ${priorityLabel(s, i.priority).toLowerCase()}',
      title: i.message,
      under: [pq(context, i.status == 'answered' ? 'answered' : 'open'), ?assignee].join(' · '),
      tag: minutes == null
          ? supportSlaTag(s, i, textKey: Key('sla-${i.id}'))
          : i.overdue || minutes < 0
          ? V31Tag(
              label: pq(context, 'overdue'),
              icon: Icons.error_outline,
              tone: V31Tone.danger,
              textKey: Key('sla-${i.id}'),
            )
          : V31Tag(
              label: pq(
                context,
                minutes < 120 ? 'minutes' : 'hours',
              ).replaceFirst('{n}', '${minutes < 120 ? minutes : minutes ~/ 60}'),
              icon: Icons.schedule,
              tone: minutes < 60 ? V31Tone.warning : V31Tone.neutral,
              textKey: Key('sla-${i.id}'),
            ),
    );
  }
}
