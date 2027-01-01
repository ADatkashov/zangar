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
    return [
      (null, '${s['dspAllStatus']} (${n(all)})'),
      for (final v in _statuses) (v, '${dv(context, v)} · ${n(countOf(v))}'),
    ];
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

  Widget _searchField(BuildContext context) => OpsSearch(
    key: const Key('disputes-search'),
    hint: Strings.of(context)['dspSearchHint'],
    initial: _q,
    onChanged: (v) => _query(() => _q = v),
  );

  List<Widget> _actions(BuildContext context, {VoidCallback? after}) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final quiet = Theme.of(context).copyWith(
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide.none,
          foregroundColor: z.primary,
          minimumSize: const Size(48, 48),
        ),
      ),
    );
    return [
      TextButton(
        key: const Key('disputes-sort'),
        onPressed: () {
          _query(() => _oldest = !_effectiveOldest);
          after?.call();
        },
        child: Text(
          _effectiveOldest ? l['op.dsp.oldest'] : l['op.dsp.newest'],
          style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
        ),
      ),
      Theme(
        data: quiet,
        child: CsvExportButton(
          key: const Key('disputes-export'),
          filename: 'zangar-control-disputes.csv',
          fetch: () => widget.api.exportCsv(
            status: _effectiveStatus,
            reason: _reason,
            q: _q,
            from: _range?.start,
            to: _range?.end,
          ),
        ),
      ),
      IconButton(
        key: const Key('disputes-refresh'),
        tooltip: s['refresh'],
        onPressed: () {
          _load();
          after?.call();
        },
        icon: const Icon(Icons.refresh, size: 20),
      ),
    ];
  }

  /// `Открытые · N` and the reason; search, period, order, export and refresh sit in the sheet.
  Widget _phoneBar(BuildContext context) {
    final options = _statusOptions(context);
    final status = _effectiveStatus;
    return QueueChips(
      end: [
        QueueMoreChip(
          active: _q.isNotEmpty || _range != null,
          onTap: () => showQueueSheet(
            context,
            (sheet, rebuild) => [
              _searchField(sheet),
              const SizedBox(height: 8),
              if (widget.switcher case final other?) Align(alignment: AlignmentDirectional.centerStart, child: other),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DisputePeriodPill(
                    range: _range,
                    onChanged: (v) {
                      _query(() => _range = v);
                      rebuild();
                    },
                  ),
                  ..._actions(sheet, after: rebuild),
                ],
              ),
            ],
          ),
        ),
      ],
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
