import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import 'access_denied_screen.dart';
import 'kpi_tiles.dart';
import 'strings.dart';
import 'support_labels.dart';
import 'support_reply_screen.dart';
import 'support_triage.dart';
import 'control_palette.dart';
import '../realtime/live.dart';

/// Support queue with server-side filters, pagination, SLA state and assignee (ref 177 / 190, slots 072-075).
class SupportSlaQueue extends StatefulWidget {
  const SupportSlaQueue({
    super.key,
    required this.sla,
    required this.support,
    this.onGoHome,
    this.onGoSettings,
  });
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
  String _query = '';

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

  void _select(String segment) {
    if (_segment == segment) return;
    _segment = segment;
    _load();
  }

  Future<void> _open(SupportQueueItem i) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportReplyScreen(
          request: SupportRequest(
            id: i.id,
            category: i.category,
            message: i.message,
            createdAt: i.createdAt,
            status: i.status,
            orderNumber: i.orderNumber ?? '',
          ),
          api: widget.support,
          queueItem: i,
          sla: widget.sla,
        ),
      ),
    );
    if (mounted) {
      _load();
      _loadStats();
    }
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.support, onRefresh: _refreshLive, child: _screen(context));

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
    final c = _first?.counts;
    final segments = <(String, String, int?)>[
      ('open', 'supSlaOpen', c?.open),
      ('overdue', 'supSlaOverdue', c?.overdue),
      ('unassigned', 'supSlaUnassigned', c?.unassigned),
      ('mine', 'supSlaMine', c?.mine),
      ('answered', 'supSlaAnswered', c?.answered),
      ('all', 'supSegAll', c == null ? null : c.open + c.answered),
    ];
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        await _loadStats();
      },
      child: ListView(
        key: const Key('support-sla-list'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _statsBlock(s),
          const SizedBox(height: ZSpace.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (id, key, count) in segments)
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key('sup-seg-$id'),
                      label: Text(
                        count == null ? s[key] : '${s[key]} ($count)',
                      ),
                      selected: _segment == id,
                      onSelected: (_) => _select(id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('support-search'),
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              _query = v;
              _load();
            },
            decoration: InputDecoration(
              hintText: s['supSearchHint'],
              prefixIcon: const Icon(Icons.search),
              isDense: true,
            ),
          ),
          const SizedBox(height: ZSpace.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in <String?>[null, 'high', 'medium', 'low'])
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key('sup-pr-${p ?? 'all'}'),
                      label: Text(
                        p == null ? s['supAllPriorities'] : priorityLabel(s, p),
                      ),
                      selected: _priority == p,
                      onSelected: (_) {
                        _priority = p;
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          if (_loading && _items.isEmpty)
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: ZSpace.md),
                child: ZSkeleton(height: 96),
              )
          else if (_items.isEmpty)
            ZEmptyState(
              key: const Key('support-empty'),
              title: s['supportEmptyTitle'],
              message: s['supportEmptyBody'],
              actionLabel: s['refresh'],
              onAction: _load,
            )
          else ...[
            for (final i in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.md),
                child: _row(s, i),
              ),
            Text(
              '${s['supShown']}: ${_items.length} / $_total',
              key: const Key('support-shown'),
              style: Theme.of(context).textTheme.bodySmall,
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
          ],
        ],
      ),
    );
  }

  Widget _statsBlock(Strings s) {
    final st = _stats;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (st == null) {
      return _statsFailed
          ? Text(
              s['supNoData'],
              key: const Key('sla-failed'),
              style: t.bodySmall?.copyWith(color: z.muted),
            )
          : const ZSkeleton(height: 72);
    }
    String avg() {
      final m = st.averageFirstResponseMinutes;
      if (m == null) return '—';
      return m >= 120
          ? '${m ~/ 60} ${s['supHourAbbr']}'
          : '$m ${s['supMinAbbr']}';
    }

    return Column(
      key: const Key('sla-stats'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s['supSlaTitle'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        KpiGrid(
          tiles: [
            KpiTile(
              key: const Key('sla-open'),
              label: s['supSlaOpen'],
              value: '${st.open}',
              icon: Icons.inbox_outlined,
              tint: controlViolet,
            ),
            KpiTile(
              key: const Key('sla-overdue'),
              label: s['supSlaOverdue'],
              value: '${st.overdue}',
              icon: Icons.warning_amber_outlined,
              tint: z.danger,
            ),
            KpiTile(
              key: const Key('sla-avg'),
              label: s['supSlaAvg'],
              value: avg(),
              icon: Icons.timer_outlined,
              tint: controlViolet,
            ),
            KpiTile(
              key: const Key('sla-within'),
              label: s['supSlaWithin'],
              value: st.withinSlaPercent == null
                  ? '—'
                  : '${st.withinSlaPercent}%',
              icon: Icons.track_changes,
              tint: controlGreen,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        Text(
          [
            for (final p in st.byPriority)
              '${priorityLabel(s, p.priority)}: ${p.open} (${s['supSlaNorm']} ${p.slaMinutes} ${s['supMinAbbr']}, ${s['supSlaOverdue'].toLowerCase()} ${p.overdue})',
          ].join('\n'),
          key: const Key('sla-by-priority'),
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
      ],
    );
  }

  Widget _row(Strings s, SupportQueueItem i) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final sla = slaText(s, i);
    return ZCard(
      key: Key('support-${i.id}'),
      onTap: () => _open(i),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(categoryLabel(s, i.category), style: t.titleMedium),
              ZStatusBadge(
                kind: priorityKind(i.priority),
                label: priorityLabel(s, i.priority),
              ),
              ZStatusBadge(
                kind: i.status == 'answered'
                    ? ZStatusKind.confirmed
                    : ZStatusKind.pending,
                label: i.status == 'answered'
                    ? s['supStAnswered']
                    : s['supStOpen'],
              ),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(i.message, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: ZSpace.xs),
          Text(
            [
              if ((i.orderNumber ?? '').isNotEmpty) i.orderNumber!,
              i.assigneeName ??
                  (i.assigneeSubject == null
                      ? s['supUnassigned']
                      : i.assigneeSubject!),
              formatWhen(s.lang, i.createdAt),
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
          if (sla != null)
            Text(
              sla,
              key: Key('sla-${i.id}'),
              style: t.bodySmall?.copyWith(
                color: i.overdue ? z.danger : z.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}
