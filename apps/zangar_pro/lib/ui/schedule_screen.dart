import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'schedule_company_card.dart';
import 'schedule_day_view.dart';
import 'schedule_format.dart';
import 'schedule_month_view.dart';
import 'schedule_orders_section.dart';
import 'schedule_widgets.dart';
import 'restricted_state.dart';
import 'load_error_state.dart';
import 'strings.dart';

/// Schedule tab: own assigned jobs by week/month plus the availability switch.
/// The corporate working schedule is read-only here (the company owns it in ZANGAR Business).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  ProMe? _me;
  List<Job> _jobs = const [];
  List<ProScheduleDay>? _companyDays;
  Object? _error;
  bool _loading = true;
  late DateTime _selected = scheduleDay(DateTime.now());
  String _mode =
      'day'; // day | week | month (ref 57 day timeline is the default view)
  late DateTime _monthCursor = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await widget.api.me();
      final jobs = await widget.api.list();
      List<ProScheduleDay>? company;
      try {
        company = await widget.api.companySchedule();
      } catch (_) {
        company = null; // informational card only; the note below still explains ownership
      }
      if (!mounted) return;
      setState(() {
        _me = me;
        _jobs = jobs;
        _companyDays = company;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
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

  Future<void> _openAvailabilitySheet() async {
    final me = _me;
    if (me == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.sm,
          ZSpace.md,
          ZSpace.lg,
        ),
        child: AvailabilityCard(
          api: widget.api,
          initialAvailable: me.available,
          onChanged: (updated) {
            if (mounted) setState(() => _me = updated);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
    final monday = _selected.subtract(Duration(days: _selected.weekday - 1));
    final weekDays = [
      for (var i = 0; i < 7; i++) monday.add(Duration(days: i)),
    ];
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
            else if (_mode == 'week') ...[
              Row(
                children: [
                  IconButton(
                    key: const Key('week-prev'),
                    tooltip: s['a11yPrevWeek'],
                    onPressed: () => setState(
                      () => _selected = _selected.subtract(
                        const Duration(days: 7),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatWeekRange(s.lang, weekDays.first, weekDays.last),
                        key: const Key('week-range'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('week-next'),
                    tooltip: s['a11yNextWeek'],
                    onPressed: () => setState(
                      () => _selected = _selected.add(const Duration(days: 7)),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final d in weekDays)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.15,
                          child: ScheduleDayChip(
                            key: Key('schedule-day-${d.day}-${d.month}'),
                            weekday: weekdayShort(s.lang, d.weekday),
                            day: d.day,
                            semanticsLabel: [
                              formatWeekdayDate(s.lang, d),
                              if (jobsOnDay(_jobs, d).isNotEmpty)
                                formatOrdersCount(s, jobsOnDay(_jobs, d).length),
                            ].join(', '),
                            selected: scheduleDay(d) == _selected,
                            weekend: d.weekday >= 6,
                            onTap: () =>
                                setState(() => _selected = scheduleDay(d)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ] else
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
            if (_mode != 'day') ...[
              const SizedBox(height: ZSpace.md),
              ScheduleOrdersSection(
                day: _selected,
                jobs: dayJobs,
                monthStyle: _mode == 'month',
                onOpen: _open,
              ),
            ],
            const SizedBox(height: ZSpace.md),
            ScheduleCompanyCard(days: _companyDays),
            const SizedBox(height: ZSpace.md),
            AvailabilityCard(
              api: widget.api,
              initialAvailable: _me!.available,
              onChanged: (updated) {
                if (mounted) setState(() => _me = updated);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One week-strip day cell: weekday short name over the day number. Sized by content so
/// large text scales wrap the cell instead of clipping (ChoiceChip clipped at 320dp/200%).
