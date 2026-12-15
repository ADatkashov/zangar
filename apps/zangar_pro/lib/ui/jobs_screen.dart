import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_card.dart';
import 'job_screen.dart';
import 'pro_chrome.dart';
import 'restricted_state.dart';
import 'strings.dart';

ZStatusKind kindOf(JobStatus s) => switch (s) {
  JobStatus.assigned => ZStatusKind.pending,
  JobStatus.accepted ||
  JobStatus.enRoute ||
  JobStatus.arrived => ZStatusKind.confirmed,
  JobStatus.inProgress => ZStatusKind.pending,
  JobStatus.completed => ZStatusKind.success,
  JobStatus.cancelled => ZStatusKind.declined,
};

String statusLabel(Strings s, JobStatus st) => switch (st) {
  JobStatus.assigned => s['sNew'],
  JobStatus.accepted => s['sAccepted'],
  JobStatus.enRoute => s['sEnRoute'],
  JobStatus.arrived => s['sArrived'],
  JobStatus.inProgress => s['sInProgress'],
  JobStatus.completed => s['sCompleted'],
  JobStatus.cancelled => s['sCancelled'],
};

enum _Seg { all, fresh, active, history }

class _Filter {
  const _Filter({
    this.query = '',
    this.period = 'all',
    this.status = 'all',
    this.sort = 'default',
  });
  final String query;
  final String period; // all | today | tomorrow | week
  final String status; // all | fresh | active | done | cancelled (ref 20 chips)
  final String sort; // default (server order) | time (nearest slot first)
  bool get isActive =>
      query.trim().isNotEmpty ||
      period != 'all' ||
      status != 'all' ||
      sort != 'default';

  bool matches(Job j) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty &&
        !'${j.serviceTitle} ${j.address}'.toLowerCase().contains(q)) {
      return false;
    }
    final statusOk = switch (status) {
      'fresh' => j.status == JobStatus.assigned,
      'active' =>
        j.status == JobStatus.accepted ||
            j.status == JobStatus.enRoute ||
            j.status == JobStatus.arrived ||
            j.status == JobStatus.inProgress,
      'done' => j.status == JobStatus.completed,
      'cancelled' => j.status == JobStatus.cancelled,
      _ => true,
    };
    if (!statusOk) return false;
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    return switch (period) {
      'today' => sameDay(j.slot, now),
      'tomorrow' => sameDay(j.slot, now.add(const Duration(days: 1))),
      'week' =>
        !j.slot.isBefore(DateTime(now.year, now.month, now.day)) &&
            j.slot.isBefore(
              DateTime(
                now.year,
                now.month,
                now.day,
              ).add(const Duration(days: 7)),
            ),
      _ => true,
    };
  }
}

/// The specialist's jobs, read from the server. Segments (Все / Новые / Активные / История) and a local
/// search/period filter narrow the loaded list; the server stays the source of every status.
class JobsScreen extends StatefulWidget {
  const JobsScreen({
    super.key,
    required this.api,
    this.onSignOut,
    this.initialSegment,
    this.autoRefreshInterval,
  });
  final JobsApi api;
  final VoidCallback? onSignOut;

  /// Interim instead of push: silent reload on this interval + on app resume when the
  /// entrypoint sets it. Null (tests) = manual pull-to-refresh only.
  final Duration? autoRefreshInterval;

  /// Segment shown first (‘all’ by default; the dashboard may deep-link to ‘fresh’ or ‘active’ later).
  final String? initialSegment;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> with WidgetsBindingObserver {
  List<Job>? _jobs;
  Object? _error;
  bool _loading = true;
  _Seg _seg = _Seg.all;
  _Filter _filter = const _Filter();
  Timer? _autoTimer;

  @override
  void dispose() {
    _autoTimer?.cancel();
    _search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.autoRefreshInterval != null) {
      _silentLoad();
    }
  }

  /// Timer/resume reload: the current list stays visible; a failure keeps it too.
  void _silentLoad() {
    if (_jobs == null || _loading) return;
    _load(silent: true);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoTimer = Timer.periodic(interval, (_) => _silentLoad());
    }
    _seg = switch (widget.initialSegment) {
      'fresh' => _Seg.fresh,
      'active' => _Seg.active,
      'history' => _Seg.history,
      _ => _Seg.all,
    };
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final jobs = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobScreen(job: job, api: widget.api),
      ),
    );
    if (mounted) _load(); // the job may have changed on the way: the list always reflects the server
  }

  Future<void> _openFilter() async {
    final result = await Navigator.of(context).push<_Filter>(
      MaterialPageRoute<_Filter>(
        builder: (_) => _FilterScreen(initial: _filter),
      ),
    );
    if (result != null && mounted) {
      _search.text = result.query;
      setState(() => _filter = result);
    }
  }

  bool _inSeg(Job j) => switch (_seg) {
    _Seg.all => true,
    _Seg.fresh => j.status == JobStatus.assigned,
    _Seg.active =>
      j.status == JobStatus.accepted ||
          j.status == JobStatus.enRoute ||
          j.status == JobStatus.arrived ||
          j.status == JobStatus.inProgress,
    _Seg.history =>
      j.status == JobStatus.completed || j.status == JobStatus.cancelled,
  };

  int _count(_Seg seg) {
    final jobs = _jobs ?? const <Job>[];
    return jobs
        .where(
          (j) => switch (seg) {
            _Seg.all => true,
            _Seg.fresh => j.status == JobStatus.assigned,
            _Seg.active =>
              j.status == JobStatus.accepted ||
                  j.status == JobStatus.enRoute ||
                  j.status == JobStatus.arrived ||
                  j.status == JobStatus.inProgress,
            _Seg.history =>
              j.status == JobStatus.completed ||
                  j.status == JobStatus.cancelled,
          },
        )
        .length;
  }

  late final TextEditingController _search = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final header = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s['tabOrders'],
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
            ),
            IconButton(
              key: const Key('refresh'),
              tooltip: s['refresh'],
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
            if (widget.onSignOut != null)
              IconButton(
                key: const Key('sign-out'),
                tooltip: s['signOut'],
                onPressed: widget.onSignOut,
                icon: const Icon(Icons.logout),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final seg in _Seg.values) ...[
                _SegChip(
                  label: segLabel(s, seg),
                  labelKey: Key('seg-${seg.name}'),
                  count: _count(seg),
                  selected: _seg == seg,
                  onTap: _loading && _jobs == null
                      ? null
                      : () => setState(() => _seg = seg),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: z.card,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.25 : 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TextField(
                  key: const Key('jobs-search'),
                  controller: _search,
                  onChanged: (v) => setState(
                    () => _filter = _Filter(
                      query: v,
                      period: _filter.period,
                      status: _filter.status,
                      sort: _filter.sort,
                    ),
                  ),
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: s['searchHintLong'],
                    hintStyle: TextStyle(fontSize: 16, color: z.muted),
                    prefixIcon: Icon(Icons.search, size: 26, color: z.ink),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: dark ? ProPalette.tileDark : const Color(0xFFDDF4E6),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: const Key('jobs-filter'),
                borderRadius: BorderRadius.circular(14),
                onTap: _openFilter,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Tooltip(
                    message: s['filterTitle'],
                    child: Icon(Icons.tune, size: 26, color: z.primary),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      if (_seg != _Seg.all)
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 18, 0),
          child: switch (_seg) {
            _Seg.active => Text(
              s['secActiveCount'].replaceAll('{n}', '${_count(_Seg.active)}'),
              style: TextStyle(fontSize: 15, color: z.muted),
            ),
            _ => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _seg == _Seg.fresh ? s['secNewTitle'] : s['secHistTitle'],
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _seg == _Seg.fresh ? s['secNewBody'] : s['secHistBody'],
                  style: TextStyle(fontSize: 14, color: z.muted, height: 1.3),
                ),
              ],
            ),
          },
        ),
      const SizedBox(height: 8),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _body(s, header),
    );
  }

  String segLabel(Strings s, _Seg seg) => switch (seg) {
    _Seg.all => s['segAll'],
    _Seg.fresh => s['segNew'],
    _Seg.active => s['segActive'],
    _Seg.history => s['segHistory'],
  };

  /// Header (title, segments, search) scrolls with the content so 320dp / 200% text never starves the list.
  Widget _state(List<Widget> header, Widget state) => ListView(
    children: [
      ...header,
      SizedBox(height: 420, child: state),
    ],
  );

  Widget _body(Strings s, List<Widget> header) {
    if (_loading && _jobs == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ...header,
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: Row(
                children: [
                  const ZSkeleton(width: 64, height: 64),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ZSkeleton(width: i == 0 ? 170 : 130, height: 16),
                        const SizedBox(height: ZSpace.sm),
                        const ZSkeleton(width: 100, height: 14),
                        const SizedBox(height: ZSpace.sm),
                        const ZSkeleton(width: 64, height: 14),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _jobs == null) {
      if (e is JobsApiException && e.offline) {
        return _state(
          header,
          ProCenteredState(
            key: const Key('jobs-offline'),
            illustration: const ProOfflineIllustration(),
            title: s['offlineTitle'],
            message: s['offlineBody'],
            child: FilledButton.icon(
              key: const Key('jobs-offline-retry'),
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 20),
              label: Text(s['retry']),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        );
      }
      if (e is JobsApiException && e.deactivated) {
        return _state(
          header,
          ProCenteredState(
            key: const Key('deactivated'),
            illustration: const ProDeactivatedIllustration(),
            title: s['deactivatedTitle'],
            message: s['deactivatedBody'],
          ),
        );
      }
      if (e is JobsApiException && e.notLinked) {
        return _state(
          header,
          ProCenteredState(
            key: const Key('not-linked'),
            illustration: const ProWaitingIllustration(),
            title: s['waitingLinkTitle'],
            message: s['waitingLinkBody'],
            child: FilledButton(
              onPressed: _load,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s['checkAgain']),
            ),
          ),
        );
      }
      if (e is JobsApiException && e.restricted) {
        return _state(header, RestrictedState(api: widget.api, onRetry: _load));
      }
      return _state(
        header,
        ProCenteredState(
          key: const Key('jobs-error'),
          illustration: const ProServerIllustration(),
          title: s['serverErrorTitle'],
          message: s['serverErrorBody'],
          child: FilledButton.icon(
            key: const Key('jobs-error-retry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(s['retry']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      );
    }
    final jobs =
        (_jobs ?? const <Job>[])
            .where((j) => _inSeg(j) && _filter.matches(j))
            .toList()
          ..sort((a, b) {
            if (_filter.sort == 'time') return a.slot.compareTo(b.slot);
            int rank(JobStatus st) => st == JobStatus.completed
                ? 1
                : st == JobStatus.cancelled
                ? 2
                : 0;
            final ra = rank(a.status), rb = rank(b.status);
            return ra != rb ? ra - rb : a.slot.compareTo(b.slot);
          });
    if (jobs.isEmpty) {
      final (title, body) = _filter.isActive
          ? (s['jobsEmptyTitle'], s['jobsEmptyBody'])
          : switch (_seg) {
              _Seg.all => (s['jobsEmptyTitle'], s['jobsEmptyBody']),
              _Seg.fresh => (s['noAssignedTitle'], s['noAssignedBody']),
              _Seg.active => (s['activeEmptyTitle'], s['activeEmptyBody']),
              _Seg.history => (s['historyEmptyTitle'], s['historyEmptyBody']),
            };
      return _state(
        header,
        ProCenteredState(
          key: const Key('jobs-empty'),
          illustration: const ProClipboardIllustration(),
          title: title,
          message: body,
          child: Align(
            alignment: Alignment.center,
            child: FilledButton.icon(
              key: const Key('jobs-empty-action'),
              onPressed: _filter.isActive
                  ? () => setState(() => _filter = const _Filter())
                  : _load,
              icon: const Icon(Icons.refresh, size: 20),
              label: Text(_filter.isActive ? s['reset'] : s['refresh']),
              style: FilledButton.styleFrom(
                minimumSize: const Size(190, 50),
                backgroundColor: ProPalette.tile(
                  Theme.of(context).brightness == Brightness.dark,
                ),
                foregroundColor: ZangarColors.of(context).primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: Builder(
        builder: (context) {
          // history is grouped by day (ref 19); the other segments are a flat list
          final rows = <Object>[];
          DateTime? lastDay;
          for (final j in jobs) {
            final d = DateTime(j.slot.year, j.slot.month, j.slot.day);
            if (_seg == _Seg.history && d != lastDay) {
              rows.add(relativeDay(s, j.slot));
              lastDay = d;
            }
            rows.add(j);
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: rows.length + 1,
            separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 8 : 12),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: header,
                );
              }
              final row = rows[i - 1];
              if (row is String) {
                final z = ZangarColors.of(context);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 18, 0),
                  child: Text(
                    row,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: z.muted,
                    ),
                  ),
                );
              }
              final j = row as Job;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: KeyedSubtree(
                  key: Key('job-${j.id}'),
                  child: ProJobCard(
                    job: j,
                    statusLabel: statusLabel(s, j.status),
                    onTap: () => _open(j),
                    variant: switch (_seg) {
                      _Seg.fresh => ProJobCardVariant.fresh,
                      _Seg.active => ProJobCardVariant.active,
                      _Seg.history => ProJobCardVariant.history,
                      _Seg.all => ProJobCardVariant.standard,
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Segment chip with a count capsule (refs 16-19): selected = deep emerald, white text.
class _SegChip extends StatelessWidget {
  const _SegChip({
    required this.label,
    required this.labelKey,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Key labelKey;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected ? Colors.white : z.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFF07784F) : z.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? Colors.transparent
                : z.outline.withValues(alpha: 0.6),
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    key: labelKey,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.28)
                          : (dark
                                ? const Color(0xFF2A2D36)
                                : const Color(0xFFEFEDEA)),
                      shape: count < 100 ? BoxShape.circle : BoxShape.rectangle,
                      borderRadius: count < 100
                          ? null
                          : BorderRadius.circular(13),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ref 20: order filters as a full screen (status chips, period chips, sort radios).
/// Service-type checkboxes and sort-by-distance from the mock are absent: the Pro job
/// model carries no service category and no distance, so those sections would be fake.
class _FilterScreen extends StatefulWidget {
  const _FilterScreen({required this.initial});
  final _Filter initial;

  @override
  State<_FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<_FilterScreen> {
  late final _query = TextEditingController(text: widget.initial.query);
  late String _period = widget.initial.period;
  late String _status = widget.initial.status;
  late String _sort = widget.initial.sort;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, Key key) {
    final z = ZangarColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? z.primary : z.skeleton,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(Icons.check, color: Colors.white, size: 18),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : z.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context,
    IconData icon,
    String title,
    Widget child,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: z.primary, size: 24),
              const SizedBox(width: 10),
              Text(
                title,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          child,
        ],
      ),
    );
  }

  Widget _radioRow(String value, String label, bool selected) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: InkWell(
        key: Key('filter-sort-$value'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _sort = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? z.primary.withValues(alpha: 0.08) : z.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? z.primary : z.outline.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? z.primary : z.outline,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: z.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(s['filterTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            s['filterSubtitle'],
            style: t.bodyMedium?.copyWith(color: z.muted),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('filter-query'),
            controller: _query,
            decoration: InputDecoration(
              hintText: s['searchHint'],
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.layers_outlined,
            s['filterStatus'],
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                for (final (value, labelKey) in const [
                  ('all', 'filterStatusAll'),
                  ('fresh', 'filterStatusNew'),
                  ('active', 'filterStatusActive'),
                  ('done', 'filterStatusDone'),
                  ('cancelled', 'filterStatusCancelled'),
                ])
                  _chip(
                    s[labelKey],
                    _status == value,
                    () => setState(() => _status = value),
                    Key('filter-status-$value'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.calendar_month_outlined,
            s['filterPeriod'],
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                for (final (value, labelKey) in const [
                  ('all', 'periodAll'),
                  ('today', 'periodToday'),
                  ('tomorrow', 'periodTomorrow'),
                  ('week', 'periodWeek'),
                ])
                  _chip(
                    s[labelKey],
                    _period == value,
                    () => setState(() => _period = value),
                    Key('period-$value'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.swap_vert,
            s['filterSort'],
            Column(
              children: [
                _radioRow('default', s['sortDefault'], _sort == 'default'),
                _radioRow('time', s['sortTime'], _sort == 'time'),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('filter-apply'),
            onPressed: () => Navigator.pop(
              context,
              _Filter(
                query: _query.text,
                period: _period,
                status: _status,
                sort: _sort,
              ),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['apply']),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('filter-reset'),
            onPressed: () => Navigator.pop(context, const _Filter()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: dark
                  ? ProPalette.tileDark
                  : const Color(0xFFDDF4E6),
              foregroundColor: z.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['reset']),
          ),
        ],
      ),
    );
  }
}
