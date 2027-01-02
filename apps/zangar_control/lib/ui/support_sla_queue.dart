import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import 'access_denied_screen.dart';
import 'dispute_v31.dart';
import 'localization/dispute_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'phone_queue.dart';
import 'strings.dart';
import 'support_labels.dart';
import 'support_reply_screen.dart';
import 'support_sla_stats.dart';
import 'support_triage.dart';
import '../realtime/live.dart';

part 'support_sla_phone.dart';

/// Support queue with server-side filters, pagination, SLA state and assignee (ref 177 / 190, slots 072-075).
class SupportSlaQueue extends StatefulWidget {
  const SupportSlaQueue({
    super.key,
    required this.sla,
    required this.support,
    this.onGoHome,
    this.onGoSettings,
    this.switcher,
  });

  /// On a phone, the chip that leads to the other queue of the section.
  final Widget? switcher;
  final SupportSlaApi sla;
  final SupportApi support;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<SupportSlaQueue> createState() => _SupportSlaQueueState();
}

class _SupportSlaQueueState extends State<SupportSlaQueue> {
  static const _pageSize = 20;
  final _search = TextEditingController();
  final _items = <SupportQueueItem>[];
  SupportQueuePage? _first;
  SupportSla? _stats;
  bool _statsFailed = false;
  Object? _error;
  bool _loading = true;
  bool _more = false;
  int _total = 0;
  // Exactly one segment is active: all | open | answered | overdue | unassigned | mine.
  String _segment = 'open';
  String? _priority;
  bool _moreOpen = false;
  String _query = '';
  SupportQueueItem? _selected;

  @override
  void initState() {
    super.initState();
    _load();
    _loadStats();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final v = await widget.sla.sla();
      if (mounted) setState(() => _stats = v);
    } catch (_) {
      if (mounted) setState(() => _statsFailed = true);
    }
  }

  Future<SupportQueuePage> _fetch(int offset) => widget.sla.queue(
    status: switch (_segment) {
      'open' => 'open',
      'answered' => 'answered',
      _ => null,
    },
    priority: _priority,
    assignee: switch (_segment) {
      'unassigned' => 'unassigned',
      'mine' => 'me',
      _ => null,
    },
    overdue: _segment == 'overdue' ? true : null,
    query: _query,
    limit: _pageSize,
    offset: offset,
  );

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _fetch(0);
      if (!mounted) return;
      setState(() {
        _selected = null; // a new filter or search starts from its first row
        _first = page;
        _items
          ..clear()
          ..addAll(page.items);
        _total = page.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Statistics and as many rows as are loaded now, without skeletons; filters and scroll stay.
  Future<void> _refreshLive() async {
    if (_loading || _more) return;
    final filters = (_segment, _priority, _query);
    final shown = _items.length;
    await silently(widget.sla.sla, (stats) {
      if (mounted) setState(() => _stats = stats);
    });
    await silently(
      () async {
        final first = await _fetch(0);
        final rows = [...first.items];
        while (rows.length < shown && rows.length < first.total) {
          final next = await _fetch(rows.length);
          if (next.items.isEmpty) break;
          rows.addAll(next.items);
        }
        return (first: first, rows: rows);
      },
      (read) {
        if (!mounted || filters != (_segment, _priority, _query) || _loading || _more) return;
        setState(() {
          _first = read.first;
          _items
            ..clear()
            ..addAll(read.rows);
          _total = read.first.total;
          _error = null;
        });
      },
    );
  }

  Future<void> _loadMore() async {
    if (_more) return;
    setState(() => _more = true);
    try {
      final page = await _fetch(_items.length);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
      });
    } catch (_) {
      // Keep what is shown; the button stays for a retry.
    } finally {
      if (mounted) setState(() => _more = false);
    }
  }

  void _togglePriority() => setState(() => _moreOpen = !_moreOpen);
  void _select(String segment) {
    if (_segment == segment) return;
    _segment = segment;
    _load();
  }

  SupportRequest _request(SupportQueueItem i) => SupportRequest(
    id: i.id,
    category: i.category,
    message: i.message,
    createdAt: i.createdAt,
    status: i.status,
    orderNumber: i.orderNumber ?? '',
  );

  Future<void> _open(SupportQueueItem i) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportReplyScreen(request: _request(i), api: widget.support, queueItem: i, sla: widget.sla),
      ),
    );
    if (mounted) {
      _load();
      _loadStats();
    }
  }

  /// The open request was answered: read the queue again and move to what is waiting now.
  Future<void> _answered() async {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(dv(context, 'replySent'))));
    await _refreshLive();
    await _loadStats();
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.support, onRefresh: _refreshLive, child: v31Scope(_screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final e = _error;
    if (e != null && _first == null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(
          key: const Key('support-forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('support-error'),
        title: s['supportLoadFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) => v31Desk(context, bounds.maxWidth)
          ? _desk(context, s)
          : bounds.maxWidth < phoneQueueWidth
          ? _phone(context, s)
          : _narrow(context, s),
    );
  }

  Widget _bar(BuildContext context, Strings s, bool wide) {
    final z = ZV31.of(context);
    final c = _first?.counts;
    final segments = <(String, String, int?)>[
      ('open', dv(context, 'open'), c?.open),
      ('overdue', s['supSlaOverdue'], c?.overdue),
      ('unassigned', s['supSlaUnassigned'], c?.unassigned),
      ('mine', s['supSlaMine'], c?.mine),
      ('answered', s['supSlaAnswered'], c?.answered),
      ('all', s['supSegAll'], c == null ? null : c.open + c.answered),
    ];
    final pills = <Widget>[
      for (final (id, label, count) in segments)
        V31Pill(
          key: Key('sup-seg-$id'),
          label: count == null ? label : '$label · $count',
          selected: _segment == id,
          onTap: () => _select(id),
        ),
      V31Pill(
        key: const Key('sup-filters-toggle'),
        label: _priority == null ? dv(context, 'priority') : priorityLabel(s, _priority!),
        selected: _priority != null,
        chevron: true,
        onTap: () => setState(() => _moreOpen = !_moreOpen),
      ),
    ];
    final search = _searchField(s);
    if (!wide) {
      // The priority filter stays on screen: it follows the first segment instead of scrolling away.
      pills.insert(1, pills.removeLast());
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 8, children: pills),
          ),
          const SizedBox(height: 8),
          search,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 8, runSpacing: 4, children: pills),
        const SizedBox(height: 4),
        Row(
          children: [
            SizedBox(width: v31QueueWidth, child: search),
            const SizedBox(width: 16),
            if (c != null)
              Expanded(
                child: Text(
                  'SLA: ${c.overdue} ${dv(context, 'slaOverdue')} · ${c.unassigned} ${dv(context, 'slaUnassigned')}',
                  textAlign: TextAlign.end,
                  style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _priorityPanel(Strings s, {VoidCallback? onChanged}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final p in <String?>[null, 'high', 'medium', 'low'])
            V31Choice(
              key: Key('sup-pr-${p ?? 'all'}'),
              label: p == null ? s['supAllPriorities'] : priorityLabel(s, p),
              selected: _priority == p,
              onSelected: (_) {
                _priority = p;
                _load();
                onChanged?.call();
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      SupportSlaStats(stats: _stats, failed: _statsFailed),
    ],
  );

  List<Widget> _rows(
    BuildContext context,
    Strings s, {
    required bool wide,
    bool phone = false,
    SupportQueueItem? selected,
  }) => [
    for (final i in _items)
      _row(
        context,
        s,
        i,
        phone: phone,
        selected: i.id == selected?.id,
        onTap: wide ? () => setState(() => _selected = i) : () => _open(i),
      ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(
        '${s['supShown']}: ${_items.length} / $_total',
        key: const Key('support-shown'),
        style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
      ),
    ),
    if (_items.length < _total)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('support-more'),
          onPressed: _more ? null : _loadMore,
          child: Text(s['supLoadMore']),
        ),
      ),
  ];

  Widget? _state(Strings s) {
    if (_loading && _items.isEmpty) {
      return const Column(
        children: [
          ZSkeleton(height: 72),
          SizedBox(height: 16),
          ZSkeleton(height: 72),
          SizedBox(height: 16),
          ZSkeleton(height: 72),
        ],
      );
    }
    if (_items.isEmpty) {
      return ZEmptyState(
        key: const Key('support-empty'),
        title: s['supportEmptyTitle'],
        message: s['supportEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return null;
  }

  Widget _desk(BuildContext context, Strings s) {
    final state = _state(s);
    // The record on screen stays while the operator works on it, even after it leaves the filtered list.
    final selected = _selected ??= _items.isEmpty ? null : _items.first;
    return Padding(
      key: const Key('support-sla-list'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bar(context, s, true),
          if (_moreOpen)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(padding: const EdgeInsets.only(top: 8), child: _priorityPanel(s)),
            ),
          const SizedBox(height: 16),
          Expanded(
            child: state != null
                ? V31Pane(child: SingleChildScrollView(child: state))
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: v31QueueWidth,
                        child: V31Pane(
                          padding: EdgeInsets.zero,
                          child: ListView(children: _rows(context, s, wide: true, selected: selected)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: selected == null
                            ? const V31Pane(child: SizedBox.expand())
                            : SupportReplyScreen(
                                key: ValueKey('desk-${selected.id}'),
                                request: _request(selected),
                                api: widget.support,
                                queueItem: selected,
                                sla: widget.sla,
                                embedded: true,
                                onAnswered: _answered,
                                onChanged: (item) {
                                  setState(() => _selected = item);
                                  _refreshLive();
                                },
                              ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _narrow(BuildContext context, Strings s) {
    final state = _state(s);
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        await _loadStats();
      },
      child: ListView(
        key: const Key('support-sla-list'),
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _bar(context, s, false),
                if (_moreOpen) ...[const SizedBox(height: 8), _priorityPanel(s)],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (state != null) state else ..._rows(context, s, wide: false),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    Strings s,
    SupportQueueItem i, {
    required bool selected,
    required VoidCallback onTap,
    bool phone = false,
  }) {
    if (phone) return _phoneRow(context, s, i, onTap);
    final number = (i.orderNumber ?? '').isEmpty ? dv(context, 'noOrder') : '№${i.orderNumber}';
    return V31QueueItem(
      key: Key('support-${i.id}'),
      selected: selected,
      onTap: onTap,
      over: '$number · ${categoryLabel(s, i.category)}',
      title: i.message,
      under: [priorityLabel(s, i.priority), i.assigneeName ?? i.assigneeSubject ?? s['supUnassigned']].join(' · '),
      tag: supportSlaTag(s, i, textKey: Key('sla-${i.id}')),
    );
  }
}
