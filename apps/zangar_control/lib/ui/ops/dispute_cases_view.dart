import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../disputes/disputes_api.dart';
import '../../disputes/models.dart';
import '../../realtime/live.dart';
import '../dispute_presentation.dart';
import '../dispute_screen.dart';
import '../dispute_v31.dart';
import '../localization/dispute_v31_loc.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../table/csv_export_button.dart';
import '../table/table_kit.dart';
import '../wired/failure.dart';
import 'dispute_history_table.dart';
import 'dispute_queue_parts.dart';
import 'dispute_rows.dart';
import 'ops_parts.dart';

const _reasons = ['price', 'quality', 'no_show', 'damage', 'other'];
const _statuses = ['open', 'resolved', 'rejected', 'cancelled'];

/// Disputes queue and history (slots 067/071, Figma 127:245697, 127:249290): wide, the open queue beside the record and
/// its context and the closed ones as a table; on a phone a list. Counts, filters, order, export and pages come from the
/// server. The amount is the order price. No client name or deadline: the row has none.
class DisputeCasesView extends StatefulWidget {
  const DisputeCasesView({super.key, required this.api, required this.onOpen, this.disputes});
  final DisputeCasesApi api;
  final Future<void> Function(Dispute) onOpen;

  /// The thread and photo calls of the record shown beside the queue; without it there is no side-by-side layout.
  final DisputesApi? disputes;

  @override
  State<DisputeCasesView> createState() => _DisputeCasesViewState();
}

class _DisputeCasesViewState extends State<DisputeCasesView> {
  String? _status;
  bool _statusChosen = false;
  String? _reason;
  String _q = '';
  DateTimeRange? _range;
  bool? _oldest;
  int _page = 0;
  int _size = 20;
  bool _wide = false;

  DisputeCasePage? _data;
  Object? _error;
  bool _loading = true;
  bool _started = false;
  int _generation = 0;
  Dispute? _selected;

  /// The wide screen starts on the open queue, oldest first; the phone keeps the whole list, newest first.
  String? get _effectiveStatus => _statusChosen ? _status : (_wide ? 'open' : null);
  bool get _effectiveOldest => _oldest ?? _wide;

  Future<DisputeCasePage> _fetch() => widget.api.page(
    status: _effectiveStatus,
    reason: _reason,
    q: _q,
    from: _range?.start,
    to: _range?.end,
    oldestFirst: _effectiveOldest,
    limit: _size,
    offset: _page * _size,
  );

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _fetch();
      if (!mounted || generation != _generation) return;
      if (r.items.isEmpty && _page > 0) {
        _page = 0;
        await _load();
        return;
      }
      setState(() {
        _data = r;
        _loading = false;
        _keepSelection(r);
      });
    } on Object catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = null;
        _error = e;
        _loading = false;
      });
    }
  }

  void _keepSelection(DisputeCasePage page) {
    if (page.items.any((r) => r.id == _selected?.id)) return;
    _selected = page.items.isEmpty ? null : disputeFromRow(page.items.first);
  }

  /// The same page again, without skeletons; a failed read keeps what is shown, and the open record stays.
  Future<void> _reloadSilently() async {
    if (_loading) return;
    final generation = _generation;
    await silently(_fetch, (r) {
      if (!mounted || generation != _generation) return;
      if (r.items.isEmpty && _page > 0) {
        _page = 0;
        unawaited(_load());
        return;
      }
      setState(() {
        _data = r;
        _error = null;
        _selected ??= r.items.isEmpty ? null : disputeFromRow(r.items.first);
      });
    });
  }

  void _query(VoidCallback change) {
    change();
    _page = 0;
    _load();
  }

  void _setStatus(String? v) => _query(() {
    _status = v;
    _statusChosen = true;
  });

  Future<void> _open(DisputeCaseRow r) async {
    await widget.onOpen(disputeFromRow(r));
    if (mounted) await _load(); // the list always reflects the server
  }

  void _decided(DisputeDecisionResult result) {
    final done = result.dispute;
    final items = _data?.items ?? const <DisputeCaseRow>[];
    final at = items.indexWhere((r) => r.id == done.id);
    final rest = [
      for (final r in items)
        if (r.id != done.id) r,
    ];
    final next = rest.isEmpty ? null : rest[at.clamp(0, rest.length - 1)];
    final number = done.orderNumber.isEmpty ? '' : ' №${done.orderNumber}';
    final text = [
      '${dv(context, 'sentFor')}$number.',
      if (result.returnRequestedTenge > 0) '${Loc.of(context)['pay.dsp.requested']}.',
      if (next != null) dv(context, 'nextOpened'),
    ].join(' ');
    final screen = MediaQuery.sizeOf(context).width;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(left: 24, bottom: 24, right: (screen - v31QueueWidth - 24).clamp(24, screen)),
      ),
    );
    setState(() => _selected = next == null ? null : disputeFromRow(next));
    _reloadSilently();
  }

  @override
  Widget build(BuildContext context) => v31Scope(
    (context) => LayoutBuilder(
      builder: (context, bounds) {
        final wide = widget.disputes != null && v31Desk(context, bounds.maxWidth);
        if (!_started || wide != _wide) {
          final changed = !_started || !_statusChosen || _oldest == null;
          _started = true;
          _wide = wide;
          if (changed) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _load() : null);
        }
        return RealtimeRefresh(
          topics: LiveTopics.disputes,
          onRefresh: _reloadSilently,
          child: _wide && _effectiveStatus == 'open' ? _desk(context) : _list(context, bounds.maxWidth),
        );
      },
    ),
  );

  Widget _desk(BuildContext context) {
    final z = ZV31.of(context);
    final state = _state(context);
    final data = _data;
    final selected = _selected;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bar(context, true),
          const SizedBox(height: 16),
          Expanded(
            child: state != null
                ? V31Pane(child: state)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: v31QueueWidth,
                        child: V31Pane(
                          padding: EdgeInsets.zero,
                          child: ListView(
                            key: const Key('ops-scroll'),
                            children: [
                              for (final r in data!.items)
                                DisputeQueueRow(
                                  row: r,
                                  selected: r.id == selected?.id,
                                  onTap: () {
                                    setState(() => _selected = disputeFromRow(r));
                                  },
                                ),
                              if (data.total > data.items.length || _page > 0)
                                Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _pager(data)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: selected == null
                            ? V31Pane(child: ColoredBox(color: z.surface))
                            : DisputeScreen(
                                key: ValueKey('desk-${selected.id}'),
                                dispute: selected,
                                api: widget.disputes!,
                                cases: widget.api,
                                embedded: true,
                                onDecided: _decided,
                              ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, double width) {
    final table = width >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final state = _state(context);
    final data = _data;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('ops-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        // Phone rows run edge to edge (Figma 127:245769); only the filters and the pager are inset.
        padding: table ? const EdgeInsets.all(24) : const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: table ? 0 : 16),
            child: _bar(context, table),
          ),
          const SizedBox(height: 16),
          if (state != null)
            SizedBox(height: 320, child: state)
          else if (table)
            V31Pane(
              padding: EdgeInsets.zero,
              child: DisputeHistoryTable(rows: data!.items, status: _effectiveStatus, onOpen: _open),
            )
          else
            for (final r in data!.items) DisputeQueueRow(row: r, onTap: () => _open(r)),
          if (state == null && (data!.total > data.items.length || _page > 0)) _pager(data),
        ],
      ),
    );
  }

  /// The loading, failed or empty view; null when there are rows.
  Widget? _state(BuildContext context) {
    final l = Loc.of(context);
    final s = Strings.of(context);
    final error = _error;
    final data = _data;
    if (error != null) {
      final denied = error is ControlApiException && error.forbidden;
      return ZStateView(
        key: Key(denied ? 'ops-forbidden' : 'ops-error'),
        icon: denied ? Icons.lock_outline : Icons.error_outline,
        title: denied ? l['op.forbidden'] : l['op.failed'],
        message: denied ? null : failureText(l, error),
        actionLabel: denied ? null : l['retry'],
        onAction: denied ? null : _load,
      );
    }
    if (data == null || _loading) {
      return const SingleChildScrollView(
        child: Column(
          children: [
            ZSkeleton(height: 72),
            SizedBox(height: 16),
            ZSkeleton(height: 72),
            SizedBox(height: 16),
            ZSkeleton(height: 72),
          ],
        ),
      );
    }
    if (data.items.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: ZStateView(key: const Key('ops-empty'), icon: Icons.inbox_outlined, title: s['emptyTitle']),
          ),
        ],
      );
    }
    return null;
  }

  Widget _pager(DisputeCasePage data) => NumberedPager(
    prefix: 'ops',
    page: _page,
    pageSize: _size,
    count: data.items.length,
    total: data.total,
    onPage: (p) {
      _page = p;
      _load();
    },
    sizes: const [10, 20, 50],
    onSize: (n) => _query(() => _size = n),
  );

  Widget _bar(BuildContext context, bool wide) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final counts = _data?.counts;
    String n(int? v) => v == null ? '—' : '$v';
    int? countOf(String status) => switch (status) {
      'open' => counts?.open,
      'resolved' => counts?.resolved,
      'rejected' => counts?.rejected,
      _ => counts?.cancelled,
    };
    final all = counts == null ? null : counts.open + counts.resolved + counts.rejected + counts.cancelled;
    final status = _effectiveStatus;
    final options = <(String?, String)>[
      (null, '${s['dspAllStatus']} (${n(all)})'),
      for (final v in _statuses) (v, '${dv(context, v)} · ${n(countOf(v))}'),
    ];
    final desk = wide && _wide && status == 'open';
    final statusFilter = [
      if (desk)
        V31Menu(
          prefix: 'seg',
          label: '${dv(context, 'status')}: ${dv(context, 'statusOpen')}',
          options: options,
          selected: status,
          onSelected: _setStatus,
          onClear: () => _setStatus(null),
        )
      else if (wide)
        for (final (value, label) in [...options.skip(1), options.first])
          V31Pill(
            key: Key('seg-${value ?? 'all'}'),
            label: label,
            selected: status == value,
            onTap: () => _setStatus(value),
          )
      else
        V31Menu(
          prefix: 'seg',
          label: options.firstWhere((o) => o.$1 == status).$2,
          options: options,
          selected: status,
          onSelected: _setStatus,
          onClear: status == null ? null : () => _setStatus(null),
        ),
    ];
    final others = <Widget>[
      V31Menu(
        prefix: 'disputes-reason',
        label: _reason == null ? dv(context, 'reason') : reasonLabel(s, _reason!),
        options: [(null, s['dspAllTypes']), for (final r in _reasons) (r, reasonLabel(s, r))],
        selected: _reason,
        onSelected: (v) => _query(() => _reason = v),
      ),
      DisputePeriodPill(range: _range, onChanged: (v) => _query(() => _range = v)),
    ];
    final search = OpsSearch(
      key: const Key('disputes-search'),
      hint: s['dspSearchHint'],
      onChanged: (v) => _query(() => _q = v),
    );
    final quiet = Theme.of(context).copyWith(
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide.none,
          foregroundColor: z.primary,
          minimumSize: const Size(48, 48),
        ),
      ),
    );
    final actions = <Widget>[
      TextButton(
        key: const Key('disputes-sort'),
        onPressed: () => _query(() => _oldest = !_effectiveOldest),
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
        onPressed: _load,
        icon: const Icon(Icons.refresh, size: 20),
      ),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...statusFilter,
        ...others,
        if (wide) SizedBox(width: 220, child: search),
        ...actions,
        if (!wide) search,
      ],
    );
  }
}
