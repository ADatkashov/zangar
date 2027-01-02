import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'schedule_day_view.dart';
import 'schedule_history_screen.dart';
import 'schedule_month_view.dart';
import 'schedule_week_view.dart';
import 'schedule_widgets.dart';
import 'time_off_screen.dart';
import 'work_schedule_screen.dart';
import 'restricted_state.dart';
import 'load_error_state.dart';
import 'strings.dart';

/// Schedule tab: own assigned jobs by day, week and month, and the way to their history.
/// The corporate working schedule is read-only here (the company owns it in ZANGAR Business).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.api, this.initialMode = 'day'});
  final JobsApi api;

  /// day | week | month; day (ref 57) is the default view.
  final String initialMode;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  ProMe? _me;
  List<Job> _jobs = const [];
  List<ProScheduleDay>? _companyDays;
  List<ProScheduleDay> _ownDays = const [];
  Object? _error;
  bool _loading = true;
  late DateTime _selected = scheduleDay(CityTime.now());
  late String _mode = widget.initialMode;
  late DateTime _monthCursor = DateTime(
    CityTime.now().year,
    CityTime.now().month,
  );

  @override
  void initState() {
    super.initState();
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
      final me = await widget.api.me();
      final jobs = await widget.api.list();
      List<ProScheduleDay>? company;
      var own = silent ? _ownDays : const <ProScheduleDay>[];
      try {
        company = await widget.api.companySchedule();
        if (widget.api case final OwnHoursApi api) own = await api.ownSchedule();
      } catch (_) {
        company = silent ? _companyDays : null; // the hours line is simply absent
      }
      if (!mounted) return;
      setState(() {
        _me = me;
        _jobs = jobs;
        _companyDays = company;
        _ownDays = own;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || silent) return;
      showRefreshFailed(context, e, _me);
      _error = e;
      setState(() => _loading = false);
    }
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobScreen(job: job, api: widget.api),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openWorkSchedule() => openWorkScheduleScreen(
    context,
    api: widget.api,
    me: _me!,
    days: _companyDays,
    onMeChanged: (updated) {
      if (mounted) setState(() => _me = updated);
    },
  );

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ScheduleHistoryScreen(api: widget.api)),
    );
    if (mounted) _load(silent: true);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.order, RealtimeTopics.availability},
    onRefresh: _onSignal,
    child: ScheduleTheme(child: Builder(builder: _content)),
  );

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    if (_loading && _me == null && _error == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [
          ZSkeleton(height: 120),
          SizedBox(height: ZSpace.md),
          ZSkeleton(height: 160),
        ],
      );
    }
    final e = _error;
    if (e != null && _me == null) {
      if (e is JobsApiException && e.offline) {
        return ZOfflineState(
          key: const Key('schedule-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      if (e is JobsApiException && e.deactivated) {
        return ZStateView(
          key: const Key('schedule-deactivated'),
          icon: Icons.lock_outline,
          title: s['deactivatedTitle'],
          message: s['deactivatedBody'],
        );
      }
      if (e is JobsApiException && e.notLinked) {
        return ZStateView(
          key: const Key('schedule-waiting'),
          icon: Icons.hourglass_empty,
          title: s['waitingLinkTitle'],
          message: s['waitingLinkBody'],
          actionLabel: s['checkAgain'],
          onAction: _load,
        );
      }
      if (e is JobsApiException && e.restricted) {
        return RestrictedState(api: widget.api, onRetry: _load);
      }
      return ProLoadErrorState(
        key: const Key('schedule-error'),
        error: e,
        onRetry: _load,
      );
    }
    return Material(
      color: Colors.transparent,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          children: [
            ScheduleModeSwitch(
              mode: _mode,
              labels: {
                'day': s['scheduleDay'],
                'week': s['scheduleWeek'],
                'month': s['scheduleMonth'],
              },
              onChanged: (m) => setState(() {
                _mode = m;
                if (_mode == 'month') {
                  _monthCursor = DateTime(_selected.year, _selected.month);
                }
              }),
            ),
            const SizedBox(height: 8),
            _view(),
          ],
        ),
      ),
    );
  }

  Widget _view() => switch (_mode) {
    'week' => ScheduleWeekView(
      selected: _selected,
      jobs: _jobs,
      companyDays: _companyDays,
      onSelect: (d) => setState(() => _selected = d),
      onOpenDay: (d) => setState(() {
        _selected = d;
        _mode = 'day';
      }),
    ),
    'month' => ScheduleMonthView(
      cursor: _monthCursor,
      selected: _selected,
      jobs: _jobs,
      onSelect: (d) => setState(() => _selected = d),
      onCursor: (c) => setState(() => _monthCursor = c),
      onOpenJob: _open,
    ),
    _ => ScheduleDayView(
      selected: _selected,
      jobs: jobsOnDay(_jobs, _selected),
      companyDays: workingDays(_companyDays, _ownDays),
      onSelect: (d) => setState(() => _selected = d),
      onOpenJob: _open,
      onOpenCompanyHours: _openWorkSchedule,
      onOpenHistory: _openHistory,
      onOpenTimeOff: () => openTimeOffScreen(context, api: widget.api),
    ),
  };
}
