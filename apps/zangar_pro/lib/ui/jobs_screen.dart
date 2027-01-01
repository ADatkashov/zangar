import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'jobs_empty_state.dart';
import 'load_error_state.dart';
import 'pro_chrome.dart';
import 'pro_v31.dart';
import 'restricted_state.dart';
import 'strings.dart';

import '../jobs/job_filter.dart';
import 'job_list.dart';
import 'job_filter_screen.dart';
export 'job_status.dart' show kindOf, statusLabel;

/// The specialist's jobs, read from the server. Segments (Все / Новые / Активные / История) and a local
/// search/period filter narrow the loaded list; the server stays the source of every status.
/// Segment and filter the person chose; the shell keeps one so that switching tabs and coming back
/// does not reset them (the list itself is still reloaded fresh).
class JobsViewMemory {
  JobSegment segment = JobSegment.all;
  JobFilter filter = const JobFilter();
}

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key, required this.api, this.onSignOut, this.initialSegment, this.autoRefreshInterval, this.memory});
  final JobsViewMemory? memory;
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
  JobSegment _seg = JobSegment.all;
  JobFilter _filter = const JobFilter();
  Timer? _autoTimer;
  BuildContext? _themed;

  @override
  void dispose() {
    widget.memory
      ?..segment = _seg
      ..filter = _filter;
    _autoTimer?.cancel();
    _search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoRefreshInterval != null) {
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
      'fresh' => JobSegment.fresh,
      'active' => JobSegment.active,
      'history' => JobSegment.history,
      _ => widget.memory?.segment ?? JobSegment.all,
    };
    if (widget.initialSegment == null && widget.memory != null) _filter = widget.memory!.filter;
    _load();
  }

  Future<void> _onSignal() async {
    if (!_loading) await _load(silent: true);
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
      showRefreshFailed(context, e, _jobs);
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
    // The sheet takes the theme of the search field it is opened from.
    final result = await showJobFilterSheet(_themed ?? context, _filter);
    if (result != null && mounted) setState(() => _filter = result);
  }

  void _resetFilter() {
    _search.clear();
    setState(() => _filter = const JobFilter());
  }

  int _count(JobSegment seg) => (_jobs ?? const <Job>[]).where((j) => seg.includes(j.status)).length;

  late final TextEditingController _search = TextEditingController(text: _filter.query);

  /// `V3/Search` and the segment chips with their counts.
  List<Widget> _header(Strings s) => [
    // Inside the shell the title is in the app header; a standalone host has its own.
    if (widget.onSignOut != null) _standaloneTitle(s),
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: ZV31Search(
        key: const Key('jobs-search'),
        controller: _search,
        hint: s['searchHintLong'],
        clearLabel: s['reset'],
        filterLabel: s['filterTitle'],
        onFilter: _openFilter,
        onChanged: (v) => setState(() => _filter = JobFilter(query: v, period: _filter.period, sort: _filter.sort)),
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          spacing: 6,
          children: [
            for (final seg in JobSegment.values)
              JobSegmentChip(
                label: segLabel(s, seg),
                labelKey: Key('seg-${seg.name}'),
                count: _count(seg),
                selected: _seg == seg,
                onTap: _loading && _jobs == null ? null : () => setState(() => _seg = seg),
              ),
          ],
        ),
      ),
    ),
  ];

  Widget _standaloneTitle(Strings s) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              switch (_seg) {
                JobSegment.all => s['allOrdersTitle'],
                JobSegment.active => s['activeOrdersTitle'],
                _ => s['tabOrders'],
              },
              style: ZV31Text.headline.copyWith(color: z.ink),
            ),
          ),
          IconButton(
            key: const Key('refresh'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('sign-out'),
            tooltip: s['signOut'],
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ProV31(
    child: RealtimeRefresh(
      topics: const {RealtimeTopics.order},
      onRefresh: _onSignal,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // A builder, so the filter sheet opens with the theme of this screen.
        body: Builder(
          builder: (context) {
            _themed = context;
            final s = Strings.of(context);
            return _body(s, _header(s));
          },
        ),
      ),
    ),
  );

  String segLabel(Strings s, JobSegment seg) => switch (seg) {
    JobSegment.all => s['segAll'],
    JobSegment.fresh => s['segNew'],
    JobSegment.active => s['segActive'],
    JobSegment.history => s['segHistory'],
  };

  /// Header (title, segments, search) scrolls with the content so 320dp / 200% text never starves the list.
  Widget _state(List<Widget> header, Widget state) => ListView(
    children: [
      ...header,
      SizedBox(height: 540, child: state),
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
            titleSize: 24,
            illustration: const ProOfflineStateIllustration(),
            title: s['offlineTitle'],
            message: s['offlineBody'],
            child: FilledButton.icon(
              key: const Key('jobs-offline-retry'),
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 20),
              label: Text(s['retry']),
              style: FilledButton.styleFrom(
                minimumSize: const Size(300, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
        ProServerErrorState(
          key: const Key('jobs-error'),
          retryKey: const Key('jobs-error-retry'),
          onRetry: _load,
        ),
      );
    }
    final jobs = _filter.select(_jobs ?? const <Job>[], _seg);
    if (jobs.isEmpty) {
      return ListView(
        children: [
          ...header,
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: JobsEmptyState(
            segment: _seg,
            filterActive: _filter.isActive,
            onReset: _resetFilter,
            onRefresh: _load,
            onGoToNew: () => setState(() => _seg = JobSegment.fresh),
            ),
          ),
        ],
      );
    }
    return JobList(header: header, jobs: jobs, segment: _seg, onRefresh: _load, onOpen: _open);
  }
}
