import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'job_card.dart' show hhmm;
import 'jobs_screen.dart' show statusLabel;
import 'pro_chrome.dart';
import 'restricted_state.dart';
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
  late DateTime _selected = _day(DateTime.now());
  String _mode =
      'day'; // day | week | month (ref 57 day timeline is the default view)
  late DateTime _monthCursor = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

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
    if (mounted) _load();
  }

  List<Job> _jobsOn(DateTime day) {
    final d = _day(day);
    return _jobs.where((j) => _day(j.slot) == d).toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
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
        _selected = _day(picked);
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

  /// Ref 57 day view: date switcher pill + a vertical timeline of the selected day's jobs,
  /// tinted by status. Durations are not in the Pro contract, so cards show the start time.
  Widget _dayTimeline(Strings s, TextTheme t, ZangarColors z) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final today = _day(DateTime.now());
    final isToday = _selected == today;
    final dateLabel = isToday
        ? '${s['today']}, ${formatDayLong(s.lang, _selected)}'
        : formatDayLong(s.lang, _selected);
    final jobs = _jobsOn(_selected);

    (Color, Color, Color) tint(JobStatus status) => switch (status) {
      JobStatus.completed || JobStatus.inProgress => (
        dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB),
        const Color(0xFF007048),
        const Color(0xFF007048),
      ),
      JobStatus.arrived || JobStatus.enRoute => (
        dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB),
        const Color(0xFF2663BC),
        const Color(0xFF2663BC),
      ),
      JobStatus.cancelled => (
        dark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC),
        const Color(0xFFD92D20),
        const Color(0xFFD92D20),
      ),
      _ => (
        dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB),
        const Color(0xFF2663BC),
        const Color(0xFF2663BC),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('day-prev'),
              tooltip: s['scheduleDay'],
              onPressed: () => setState(
                () => _selected = _selected.subtract(const Duration(days: 1)),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: InkWell(
                key: const Key('day-picker'),
                borderRadius: BorderRadius.circular(999),
                onTap: _pickDay,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: z.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: z.outline.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        color: Color(0xFF007048),
                        size: 22,
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          dateLabel,
                          key: const Key('day-label'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyLarge?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: ZSpace.xs),
                      Icon(Icons.expand_more, color: z.muted, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('day-next'),
              tooltip: s['scheduleDay'],
              onPressed: () => setState(
                () => _selected = _selected.add(const Duration(days: 1)),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (jobs.isEmpty)
          ZCard(
            key: const Key('schedule-empty'),
            child: Text(
              s['noJobsDay'],
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          )
        else
          for (var i = 0; i < jobs.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 46,
                  child: Padding(
                    padding: const EdgeInsets.only(top: ZSpace.sm),
                    child: Text(
                      hhmm(jobs[i].slot),
                      textAlign: TextAlign.right,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Column(
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      margin: const EdgeInsets.only(top: 14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tint(jobs[i].status).$3,
                      ),
                    ),
                    if (i < jobs.length - 1)
                      Container(
                        width: 2,
                        height: 64,
                        color: z.outline.withValues(alpha: 0.7),
                      ),
                  ],
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: Material(
                      color: tint(jobs[i].status).$1,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        key: Key('schedule-job-${jobs[i].id}'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _open(jobs[i]),
                        child: Padding(
                          padding: const EdgeInsets.all(ZSpace.sm),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(
                                    alpha: dark ? 0.12 : 0.7,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.build_outlined,
                                  color: tint(jobs[i].status).$2,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: ZSpace.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            jobs[i].orderNumber ??
                                                jobs[i].serviceTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.titleSmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: ZSpace.xs),
                                        Flexible(
                                          child: ProStatusPill(
                                            status: jobs[i].status,
                                            label: statusLabel(s, jobs[i].status),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (jobs[i].orderNumber != null)
                                      Text(
                                        jobs[i].serviceTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.bodySmall?.copyWith(
                                          color: z.muted,
                                        ),
                                      ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: z.muted,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            jobs[i].address,
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall?.copyWith(
                                              color: z.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.schedule_outlined,
                                          size: 14,
                                          color: z.muted,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            formatTimeRange(jobs[i].slot, jobs[i].slotEnd),
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall?.copyWith(
                                              color: z.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        const SizedBox(height: ZSpace.md),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const Key('schedule-add-time'),
            onPressed: _openAvailabilitySheet,
            icon: const Icon(Icons.event_available_outlined),
            label: Text(
              s['addAvailableTime'],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF007048),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _companyScheduleCard(Strings s, TextTheme t, ZangarColors z) {
    final days = _companyDays;
    final byWeekday = <int, ProScheduleDay>{
      if (days != null)
        for (final d in days) d.weekday: d,
    };
    return ZCard(
      key: const Key('company-schedule'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['workingScheduleTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (days == null)
            Text(s['workScheduleNote'], style: t.bodyMedium)
          else if (days.isEmpty)
            Text(s['everyDayNote'], style: t.bodyMedium)
          else
            for (var wd = 1; wd <= 7; wd++) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(weekdayShort(s.lang, wd), style: t.bodyMedium),
                  ),
                  Text(
                    byWeekday[wd] == null
                        ? s['closedDay']
                        : '${byWeekday[wd]!.start}–${byWeekday[wd]!.end}',
                    style: t.bodyMedium?.copyWith(
                      color: byWeekday[wd] == null ? z.muted : null,
                    ),
                  ),
                ],
              ),
              if (wd < 7) const Divider(height: ZSpace.sm),
            ],
          const SizedBox(height: ZSpace.sm),
          Text(
            s['workScheduleNote'],
            key: const Key('work-schedule-note'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
  }

  /// Legend of ref 56: own orders this month / planned (not started yet) /
  /// unavailable. The third entry (ref 56) is shown when the company schedule
  /// is loaded: weekdays outside it are the unavailable days (red in the grid).
  Widget _legend(Strings s, ZangarColors z) {
    final inMonth = _jobs
        .where(
          (j) =>
              j.slot.year == _monthCursor.year &&
              j.slot.month == _monthCursor.month,
        )
        .toList();
    final planned = inMonth
        .where(
          (j) =>
              j.status == JobStatus.assigned || j.status == JobStatus.accepted,
        )
        .length;
    Widget item(Color c, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: TextStyle(fontSize: 13, color: z.ink)),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: z.outline.withValues(alpha: 0.5)),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        children: [
          item(
            const Color(0xFF007048),
            '${s['legendMine']} (${inMonth.length})',
          ),
          item(const Color(0xFF8FC2F5), '${s['legendPlanned']} ($planned)'),
          if (_companyDays != null && _companyDays!.isNotEmpty)
            item(const Color(0xFFB9BEC4), s['legendUnavailable']),
        ],
      ),
    );
  }

  Widget _monthGrid(Strings s, TextTheme t, ZangarColors z) {
    final first = DateTime(_monthCursor.year, _monthCursor.month);
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final leading = first.weekday - 1;
    final totalCells = leading + daysInMonth;
    final weeks = (totalCells + 6) ~/ 7;
    final today = _day(DateTime.now());
    Widget cell(int index) {
      final dayNum = index - leading + 1;
      if (dayNum < 1 || dayNum > daysInMonth) {
        return const Expanded(child: SizedBox.shrink());
      }
      final date = DateTime(first.year, first.month, dayNum);
      final selected = date == _selected;
      final hasJobs = _jobsOn(date).isNotEmpty;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: AspectRatio(
            aspectRatio: 1,
            child: InkWell(
              key: Key('schedule-month-day-$dayNum-${first.month}'),
              borderRadius: BorderRadius.circular(ZSpace.radius),
              onTap: () => setState(() => _selected = date),
              child: Container(
                constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF007048)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF007048)
                        : (date == today ? z.outline : Colors.transparent),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: t.bodyMedium?.copyWith(
                        color: selected
                            ? Colors.white
                            : (date.weekday >= 6
                                  ? const Color(0xFFD33B33)
                                  : null),
                        fontWeight: selected || date == today
                            ? FontWeight.w700
                            : null,
                      ),
                    ),
                    if (hasJobs)
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? Colors.white
                              : const Color(0xFF007048),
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

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('month-prev'),
              tooltip: s['scheduleMonth'],
              onPressed: () => setState(
                () => _monthCursor = DateTime(first.year, first.month - 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                monthLabel(s.lang, first),
                key: const Key('month-range'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              key: const Key('month-next'),
              tooltip: s['scheduleMonth'],
              onPressed: () => setState(
                () => _monthCursor = DateTime(first.year, first.month + 1),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (var wd = 1; wd <= 7; wd++)
              Expanded(
                child: Text(
                  weekdayShort(s.lang, wd),
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(
                    color: wd >= 6 ? const Color(0xFFD33B33) : z.muted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        for (var w = 0; w < weeks; w++)
          Row(children: [for (var i = 0; i < 7; i++) cell(w * 7 + i)]),
        const SizedBox(height: ZSpace.sm),
        _legend(s, z),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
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
      return ZErrorState(
        key: const Key('schedule-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final monday = _selected.subtract(Duration(days: _selected.weekday - 1));
    final weekDays = [
      for (var i = 0; i < 7; i++) monday.add(Duration(days: i)),
    ];
    final dayJobs = _jobsOn(_selected);
    return Material(
      color: Colors.transparent,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Text(
              _mode == 'day' ? s['scheduleDayTitle'] : s['scheduleTitle'],
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: z.ink,
                height: 1.2,
              ),
            ),
            const SizedBox(height: ZSpace.md),
            _ModeSwitch(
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
              _dayTimeline(s, t, z)
            else if (_mode == 'week') ...[
              Row(
                children: [
                  IconButton(
                    key: const Key('week-prev'),
                    tooltip: s['scheduleWeek'],
                    onPressed: () => setState(
                      () => _selected = _selected.subtract(
                        const Duration(days: 7),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      weekDays.first.month == weekDays.last.month
                          ? '${weekDays.first.day} — ${formatDayLong(s.lang, weekDays.last)}'
                          : '${formatDayLong(s.lang, weekDays.first)} — ${formatDayLong(s.lang, weekDays.last)}',
                      key: const Key('week-range'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('week-next'),
                    tooltip: s['scheduleWeek'],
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
                          child: _DayChip(
                            key: Key('schedule-day-${d.day}-${d.month}'),
                            weekday: weekdayShort(s.lang, d.weekday),
                            day: d.day,
                            selected: _day(d) == _selected,
                            weekend: d.weekday >= 6,
                            onTap: () => setState(() => _selected = _day(d)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ] else
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: _monthGrid(s, t, z),
              ),
            if (_mode != 'day') ...[
              const SizedBox(height: ZSpace.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s['dayJobs']}: ${formatDayLong(s.lang, _selected)}',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                  ),
                  Text(
                    '${dayJobs.length}',
                    style: TextStyle(fontSize: 15, color: z.muted),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              if (dayJobs.isEmpty)
                ZCard(
                  key: const Key('schedule-empty'),
                  child: Text(
                    s['noJobsDay'],
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                )
              else
                for (final j in dayJobs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: _DayRow(
                      key: Key('schedule-job-${j.id}'),
                      job: j,
                      onTap: () => _open(j),
                    ),
                  ),
            ],
            const SizedBox(height: ZSpace.md),
            _companyScheduleCard(s, t, z),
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
class _DayChip extends StatelessWidget {
  const _DayChip({
    super.key,
    required this.weekday,
    required this.day,
    required this.selected,
    required this.onTap,
    this.weekend = false,
  });
  final bool weekend;
  final String weekday;
  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      label: '$weekday $day',
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.xs,
            vertical: ZSpace.xs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF007048)
                : (weekend
                      ? (Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF3A1D1D)
                            : const Color(0xFFFDEDEC))
                      : z.card),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? const Color(0xFF007048)
                  : z.outline.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? const Color(0xFFD33B33) : z.muted),
                  fontWeight: selected || weekend ? FontWeight.w700 : null,
                ),
              ),
              Text(
                '$day',
                style: t.titleMedium?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? const Color(0xFFD33B33) : null),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Day / Week / Month switch of refs 56-58: grey track, selected segment deep emerald with white text.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.mode,
    required this.labels,
    required this.onChanged,
  });
  final String mode;
  final Map<String, String> labels;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF242A30) : const Color(0xFFE9E9EB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final e in labels.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: mode == e.key,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: mode == e.key
                          ? const Color(0xFF007048)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      e.value,
                      key: Key('schedule-mode-${e.key}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: mode == e.key ? Colors.white : z.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Selected-day order row of refs 56/58: time, tool tile, number + service + address, status pill.
class _DayRow extends StatelessWidget {
  const _DayRow({super.key, required this.job, required this.onTap});
  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final done =
        job.status == JobStatus.completed || job.status == JobStatus.inProgress;
    final tile = done
        ? (dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB))
        : (dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB));
    final fg = done ? const Color(0xFF007048) : const Color(0xFF2663BC);
    return Material(
      color: z.card,
      borderRadius: BorderRadius.circular(14),
      elevation: 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, color: fg, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.orderNumber == null
                          ? job.serviceTitle
                          : '№ ${job.orderNumber}',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                      ),
                    ),
                    if (job.orderNumber != null)
                      Text(
                        job.serviceTitle,
                        style: TextStyle(fontSize: 14, color: z.ink),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.schedule_outlined, size: 15, color: z.muted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formatTimeRange(job.slot, job.slotEnd),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: z.muted),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: z.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            job.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: z.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: ProStatusPill(
                  status: job.status,
                  label: statusLabel(s, job.status),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
