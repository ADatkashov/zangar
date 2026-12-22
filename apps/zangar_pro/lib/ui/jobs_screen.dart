import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'pro_chrome.dart';
import 'restricted_state.dart';
import 'state_illustrations.dart';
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
    final result = await Navigator.of(context)
        .push<JobFilter>(MaterialPageRoute<JobFilter>(builder: (_) => JobFilterScreen(initial: _filter)));
    if (result != null && mounted) {
      _search.text = result.query;
      setState(() => _filter = result);
    }
  }

  int _count(JobSegment seg) => (_jobs ?? const <Job>[]).where((j) => seg.includes(j.status)).length;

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
                switch (_seg) {
                  JobSegment.all => s['allOrdersTitle'],
                  JobSegment.active => s['activeOrdersTitle'],
                  _ => s['tabOrders'],
                },
                style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink, height: 1.25),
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
              for (final seg in JobSegment.values) ...[
                JobSegmentChip(
                  label: segLabel(s, seg),
                  labelKey: Key('seg-${seg.name}'),
                  count: _count(seg),
                  selected: _seg == seg,
                  onTap: _loading && _jobs == null ? null : () => setState(() => _seg = seg),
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
                    () => _filter = JobFilter(query: v, period: _filter.period, status: _filter.status, sort: _filter.sort),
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
      if (_seg != JobSegment.all)
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 18, 0),
          child: switch (_seg) {
            JobSegment.active => Text(
              s['secActiveCount'].replaceAll('{n}', '${_count(JobSegment.active)}'),
              style: TextStyle(fontSize: 15, color: z.muted),
            ),
            _ => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _seg == JobSegment.fresh ? s['secNewTitle'] : s['secHistTitle'],
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w800, color: z.ink, height: 1.25),
                ),
                const SizedBox(height: 2),
                Text(
                  _seg == JobSegment.fresh ? s['secNewBody'] : s['secHistBody'],
                  style: TextStyle(fontSize: 14, color: z.muted, height: 1.3),
                ),
              ],
            ),
          },
        ),
      const SizedBox(height: 8),
    ];
    return Scaffold(backgroundColor: Colors.transparent, body: _body(s, header));
  }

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
            illustration: const ProOfflineStateIllustration(),
            title: s['offlineTitle'],
            message: s['offlineBody'],
            child: FilledButton.icon(
              key: const Key('jobs-offline-retry'),
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 20),
              label: Text(s['retry']),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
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
        ProCenteredState(
          key: const Key('jobs-error'),
          illustration: const ProServerStateIllustration(),
          title: s['serverErrorTitle'],
          message: s['serverErrorBody'],
          child: FilledButton.icon(
            key: const Key('jobs-error-retry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(s['retry']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      );
    }
    final jobs = _filter.select(_jobs ?? const <Job>[], _seg);
    if (jobs.isEmpty) {
      final (title, body) = _filter.isActive
          ? (s['jobsEmptyTitle'], s['jobsEmptyBody'])
          : switch (_seg) {
              JobSegment.all => (s['jobsEmptyTitle'], s['jobsEmptyBody']),
              JobSegment.fresh => (s['noAssignedTitle'], s['noAssignedBody']),
              JobSegment.active => (s['activeEmptyTitle'], s['activeEmptyBody']),
              JobSegment.history => (s['historyEmptyTitle'], s['historyEmptyBody']),
            };
      return _state(
        header,
        ProCenteredState(
          key: const Key('jobs-empty'),
          illustration: ProOrdersStateIllustration(_seg == JobSegment.active ? ProOrdersArt.active : _seg == JobSegment.history ? ProOrdersArt.history : ProOrdersArt.assigned),
          title: title,
          message: body,
          child: Align(
            alignment: Alignment.center,
            child: FilledButton.icon(
              key: const Key('jobs-empty-action'),
              onPressed: _filter.isActive ? () => setState(() => _filter = const JobFilter()) : _load,
              icon: const Icon(Icons.refresh, size: 20),
              label: Text(_filter.isActive ? s['reset'] : s['refresh']),
              style: FilledButton.styleFrom(
                minimumSize: const Size(190, 50),
                backgroundColor: ProPalette.tile(Theme.of(context).brightness == Brightness.dark),
                foregroundColor: ZangarColors.of(context).primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ),
      );
    }
    return JobList(header: header, jobs: jobs, segment: _seg, onRefresh: _load, onOpen: _open);
  }
}
