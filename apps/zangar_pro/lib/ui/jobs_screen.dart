import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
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
  const _Filter({this.query = '', this.period = 'all'});
  final String query;
  final String period; // all | today | tomorrow | week
  bool get isActive => query.trim().isNotEmpty || period != 'all';

  bool matches(Job j) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty &&
        !'${j.serviceTitle} ${j.address}'.toLowerCase().contains(q)) {
      return false;
    }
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
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoRefreshInterval != null) _silentLoad();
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
    final result = await showModalBottomSheet<_Filter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _filter),
    );
    if (result != null && mounted) setState(() => _filter = result);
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s['tabOrders'],
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  key: const Key('jobs-filter'),
                  tooltip: s['filterTitle'],
                  onPressed: _openFilter,
                  icon: Icon(
                    _filter.isActive
                        ? Icons.filter_alt
                        : Icons.filter_alt_outlined,
                    color: _filter.isActive
                        ? Theme.of(context).colorScheme.primary
                        : null,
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
          const SizedBox(height: ZSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final seg in _Seg.values) ...[
                    ChoiceChip(
                      selectedColor: ZangarColors.of(context).primaryContainer,
                      label: Text(
                        '${segLabel(s, seg)} ${_count(seg)}',
                        key: Key('seg-${seg.name}'),
                      ),
                      selected: _seg == seg,
                      onSelected: _loading && _jobs == null
                          ? null
                          : (_) => setState(() => _seg = seg),
                    ),
                    const SizedBox(width: ZSpace.xs),
                  ],
                ],
              ),
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  String segLabel(Strings s, _Seg seg) => switch (seg) {
    _Seg.all => s['segAll'],
    _Seg.fresh => s['segNew'],
    _Seg.active => s['segActive'],
    _Seg.history => s['segHistory'],
  };

  Widget _body(Strings s) {
    if (_loading && _jobs == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _jobs == null) {
      if (e is JobsApiException && e.offline) {
        return ZOfflineState(
          key: const Key('jobs-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      if (e is JobsApiException && e.deactivated) {
        return ZStateView(
          key: const Key('deactivated'),
          icon: Icons.lock_outline,
          title: s['deactivatedTitle'],
          message: s['deactivatedBody'],
        );
      }
      if (e is JobsApiException && e.notLinked) {
        return ZStateView(
          key: const Key('not-linked'),
          icon: Icons.link_off,
          title: s['waitingLinkTitle'],
          message: s['waitingLinkBody'],
          actionLabel: s['checkAgain'],
          onAction: _load,
        );
      }
      if (e is JobsApiException && e.restricted) {
        return RestrictedState(api: widget.api, onRetry: _load);
      }
      return ZErrorState(
        key: const Key('jobs-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final jobs =
        (_jobs ?? const <Job>[])
            .where((j) => _inSeg(j) && _filter.matches(j))
            .toList()
          ..sort((a, b) {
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
      return ZEmptyState(
        key: const Key('jobs-empty'),
        title: title,
        message: body,
        actionLabel: _filter.isActive ? s['reset'] : s['refresh'],
        onAction: _filter.isActive
            ? () => setState(() => _filter = const _Filter())
            : _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: jobs.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          final j = jobs[i];
          return ZCard(
            key: Key('job-${j.id}'),
            onTap: () => _open(j),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      j.serviceTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    ZStatusBadge(
                      kind: kindOf(j.status),
                      label: statusLabel(s, j.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobListFact(
                  icon: Icons.schedule,
                  value: formatWhen(s.lang, j.slot),
                ),
                const SizedBox(height: ZSpace.xs),
                _JobListFact(
                  icon: Icons.location_on_outlined,
                  value: j.address,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _JobListFact extends StatelessWidget {
  const _JobListFact({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Text(value, style: TextStyle(color: colors.muted)),
        ),
      ],
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final _Filter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final _query = TextEditingController(text: widget.initial.query);
  late String _period = widget.initial.period;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.md,
          ZSpace.md,
          ZSpace.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['filterTitle'], style: t.titleMedium),
              const SizedBox(height: ZSpace.md),
              TextField(
                key: const Key('filter-query'),
                controller: _query,
                decoration: InputDecoration(
                  labelText: s['searchHint'],
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Text(s['filterPeriod'], style: t.titleSmall),
              const SizedBox(height: ZSpace.xs),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: 'all',
                    label: Text(s['periodAll'], key: const Key('period-all')),
                  ),
                  ButtonSegment(
                    value: 'today',
                    label: Text(
                      s['periodToday'],
                      key: const Key('period-today'),
                    ),
                  ),
                  ButtonSegment(
                    value: 'tomorrow',
                    label: Text(
                      s['periodTomorrow'],
                      key: const Key('period-tomorrow'),
                    ),
                  ),
                  ButtonSegment(
                    value: 'week',
                    label: Text(s['periodWeek'], key: const Key('period-week')),
                  ),
                ],
                selected: {_period},
                onSelectionChanged: (v) => setState(() => _period = v.first),
              ),
              const SizedBox(height: ZSpace.lg),
              FilledButton(
                key: const Key('filter-apply'),
                onPressed: () => Navigator.pop(
                  context,
                  _Filter(query: _query.text, period: _period),
                ),
                child: Text(s['apply']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('filter-reset'),
                onPressed: () => Navigator.pop(context, const _Filter()),
                child: Text(s['reset']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
