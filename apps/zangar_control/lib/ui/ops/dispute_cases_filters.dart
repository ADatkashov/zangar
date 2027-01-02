part of 'dispute_cases_view.dart';

/// The filter and action controls of the disputes queue, and its phone chip row.
extension _DisputeCasesFilters on _DisputeCasesViewState {
  List<(String?, String)> _statusOptions(BuildContext context) {
    final s = Strings.of(context);
    final counts = _data?.counts;
    String n(int? v) => v == null ? '—' : '$v';
    int? countOf(String status) => switch (status) {
      'open' => counts?.open,
      'resolved' => counts?.resolved,
      'rejected' => counts?.rejected,
      _ => counts?.cancelled,
    };
    final all = counts == null ? null : counts.open + counts.resolved + counts.rejected + counts.cancelled;
    return [(null, '${s['dspAllStatus']} (${n(all)})'), for (final v in _statuses) (v, '${dv(context, v)} · ${n(countOf(v))}')];
  }

  Widget _reasonMenu(BuildContext context) {
    final s = Strings.of(context);
    return V31Menu(
      prefix: 'disputes-reason',
      label: _reason == null ? dv(context, 'reason') : reasonLabel(s, _reason!),
      options: [(null, s['dspAllTypes']), for (final r in _reasons) (r, reasonLabel(s, r))],
      selected: _reason,
      onSelected: (v) => _query(() => _reason = v),
    );
  }

  Widget _periodPill() => DisputePeriodPill(range: _range, onChanged: (v) => _query(() => _range = v));

  Widget _searchField(BuildContext context) =>
      OpsSearch(key: const Key('disputes-search'), hint: Strings.of(context)['dspSearchHint'], initial: _q, onChanged: (v) => _query(() => _q = v));

  List<Widget> _actions(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final quiet = Theme.of(context).copyWith(
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(side: BorderSide.none, foregroundColor: z.primary, minimumSize: const Size(48, 48)),
      ),
    );
    return [
      TextButton(
        key: const Key('disputes-sort'),
        onPressed: () => _query(() => _oldest = !_effectiveOldest),
        child: Text(_effectiveOldest ? l['op.dsp.oldest'] : l['op.dsp.newest'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      ),
      Theme(
        data: quiet,
        child: CsvExportButton(
          key: const Key('disputes-export'),
          filename: 'zangar-control-disputes.csv',
          fetch: () => widget.api.exportCsv(status: _effectiveStatus, reason: _reason, q: _q, from: _range?.start, to: _range?.end),
        ),
      ),
    ];
  }

  /// `Открытые · N` and the reason, the two chips of the phone frame.
  Widget _phoneBar(BuildContext context) {
    final options = _statusOptions(context);
    final status = _effectiveStatus;
    return QueueChips(
      children: [
        V31Menu(
          prefix: 'seg',
          label: options.firstWhere((o) => o.$1 == status).$2,
          options: options,
          selected: status,
          onSelected: _setStatus,
          onClear: status == null ? null : () => _setStatus(null),
        ),
        _reasonMenu(context),
      ],
    );
  }
}
