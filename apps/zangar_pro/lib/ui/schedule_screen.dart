import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'live_value.dart';
import 'job_screen.dart';
import 'schedule_company_card.dart';
import 'schedule_day_view.dart';
import 'schedule_month_view.dart';
import 'schedule_orders_section.dart';
import 'schedule_week_strip.dart';
import 'schedule_widgets.dart';
import 'work_schedule_screen.dart';
import 'restricted_state.dart';
import 'load_error_state.dart';
import 'strings.dart';

/// Schedule tab: own assigned jobs by week/month plus the availability switch.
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
      try {
        company = await widget.api.companySchedule();
      } catch (_) {
        company = silent ? _companyDays : null; // informational card only; the note below still explains ownership
      }
      if (!mounted) return;
      setState(() {
        _me = me;
        _jobs = jobs;
        _companyDays = company;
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

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(_selected.year - 1, 1, 1),
      lastDate: DateTime(_selected.year + 1, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _selected = scheduleDay(picked);
        _monthCursor = DateTime(_selected.year, _selected.month);
      });
    }
  }

  Future<void> _openWorkSchedule() async {
    final mode = await openWorkScheduleScreen(
      context,
      api: widget.api,
      me: _me!,
      days: _companyDays,
      onMeChanged: (updated) {
        if (mounted) setState(() => _me = updated);
      },
    );
    if (mode != null && mounted) setState(() => _mode = mode);
  }

  Future<void> _openAvailabilitySheet() async {
    final me = _me;
    if (me == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.sm,
          ZSpace.md,
          ZSpace.lg,
        ),
        child: LiveValue<ProMe>(
          initial: me,
          topics: const {RealtimeTopics.availability},
          load: widget.api.me,
          builder: (_, current) => AvailabilityCard(
            api: widget.api,
            initialAvailable: current.available,
            onChanged: (updated) {
              if (mounted) setState(() => _me = updated);
            },
          ),
        ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.order, RealtimeTopics.availability},
    onRefresh: _onSignal,
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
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
    final dayJobs = jobsOnDay(_jobs, _selected);
    return Material(
      color: Colors.transparent,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Semantics(
              header: true,
              child: Text(
              switch (_mode) {
                'day' => s['scheduleDayTitle'],
                'week' => s['scheduleWeekTitle'],
                _ => s['scheduleMonthTitle'],
              },
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: z.ink,
                height: 1.2,
              ),
            ),
            ),
            const SizedBox(height: ZSpace.md),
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
            const SizedBox(height: ZSpace.sm),
            if (_mode == 'day')
              ScheduleDayTimeline(
                selected: _selected,
                jobs: dayJobs,
                onSelect: (d) => setState(() => _selected = d),
                onPickDay: _pickDay,
                onOpenJob: _open,
                onOpenAvailability: _openAvailabilitySheet,
              )
            else if (_mode == 'week')
              ScheduleWeekStrip(
                selected: _selected,
                jobs: _jobs,
                onSelect: (d) => setState(() => _selected = d),
              )
            else
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: ScheduleMonthGrid(
                  cursor: _monthCursor,
                  selected: _selected,
                  jobs: _jobs,
                  companyDays: _companyDays,
                  onSelect: (d) => setState(() => _selected = d),
                  onCursor: (c) => setState(() => _monthCursor = c),
                ),
              ),
            // Ref 57: the day view ends at "add available time"; company hours and the switch live on week/month.
            if (_mode != 'day') ...[
              const SizedBox(height: ZSpace.md),
              ScheduleOrdersSection(
                day: _selected,
                jobs: dayJobs,
                monthStyle: _mode == 'month',
                onOpen: _open,
              ),
              const SizedBox(height: ZSpace.md),
              ScheduleCompanyCard(days: _companyDays, onOpen: _openWorkSchedule),
              const SizedBox(height: ZSpace.md),
              AvailabilityCard(
                api: widget.api,
                initialAvailable: _me!.available,
                onChanged: (updated) {
                  if (mounted) setState(() => _me = updated);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One week-strip day cell: weekday short name over the day number. Sized by content so
/// large text scales wrap the cell instead of clipping (ChoiceChip clipped at 320dp/200%).
