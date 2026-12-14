import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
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
  String _mode = 'day'; // day | week | month (ref 57 day timeline is the default view)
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
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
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
    final dateLabel = isToday ? '${s['today']}, ${formatDay(s.lang, _selected)}' : formatDay(s.lang, _selected);
    final jobs = _jobsOn(_selected);

    (Color, Color, Color) tint(JobStatus status) => switch (status) {
          JobStatus.completed => (
              dark ? const Color(0xFF173325) : const Color(0xFFE9F9EE),
              const Color(0xFF079455),
              const Color(0xFF079455),
            ),
          JobStatus.inProgress || JobStatus.arrived || JobStatus.enRoute => (
              dark ? const Color(0xFF1B2A4A) : const Color(0xFFEAF2FE),
              const Color(0xFF2470E0),
              const Color(0xFF2470E0),
            ),
          JobStatus.cancelled => (
              dark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC),
              const Color(0xFFD92D20),
              const Color(0xFFD92D20),
            ),
          _ => (
              dark ? const Color(0xFF2A2A35) : const Color(0xFFF4F3FA),
              const Color(0xFF047857),
              const Color(0xFF047857),
            ),
        };

    String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('day-prev'),
              tooltip: s['scheduleDay'],
              onPressed: () => setState(() => _selected = _selected.subtract(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: InkWell(
                key: const Key('day-picker'),
                borderRadius: BorderRadius.circular(999),
                onTap: _pickDay,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                  decoration: BoxDecoration(
                    color: z.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: z.outline),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.calendar_month_outlined, color: Color(0xFF047857), size: 20),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          dateLabel,
                          key: const Key('day-label'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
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
              onPressed: () => setState(() => _selected = _selected.add(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (jobs.isEmpty)
          ZCard(
            key: const Key('schedule-empty'),
            child: Text(s['noJobsDay'], style: t.bodyMedium?.copyWith(color: z.muted)),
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
                      style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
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
                      decoration: BoxDecoration(shape: BoxShape.circle, color: tint(jobs[i].status).$3),
                    ),
                    if (i < jobs.length - 1)
                      Container(width: 2, height: 64, color: z.outline.withValues(alpha: 0.7)),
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
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: dark ? 0.12 : 0.65), borderRadius: BorderRadius.circular(12)),
                                child: Icon(Icons.handyman_outlined, color: tint(jobs[i].status).$2, size: 20),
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
                                            jobs[i].orderNumber ?? jobs[i].serviceTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                        const SizedBox(width: ZSpace.xs),
                                        ZStatusBadge(kind: kindOf(jobs[i].status), label: statusLabel(s, jobs[i].status)),
                                      ],
                                    ),
                                    if (jobs[i].orderNumber != null)
                                      Text(jobs[i].serviceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
                                    const SizedBox(height: 2),
                                    Row(children: [
                                      Icon(Icons.location_on_outlined, size: 14, color: z.muted),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          jobs[i].address,
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.bodySmall?.copyWith(color: z.muted),
                                        ),
                                      ),
                                    ]),
                                    const SizedBox(height: 2),
                                    Row(children: [
                                      Icon(Icons.schedule_outlined, size: 14, color: z.muted),
                                      const SizedBox(width: 4),
                                      Text(hhmm(jobs[i].slot), style: t.bodySmall?.copyWith(color: z.muted)),
                                    ]),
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
            label: Text(s['addAvailableTime'], style: const TextStyle(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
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
                  color: selected ? z.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(ZSpace.radius),
                  border: Border.all(
                    color: selected
                        ? z.primary
                        : (date == today ? z.outline : Colors.transparent),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: t.bodyMedium?.copyWith(
                        color: selected ? z.onPrimaryContainer : null,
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
                          color: z.primary,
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
                style: t.titleSmall,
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
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        for (var w = 0; w < weeks; w++)
          Row(children: [for (var i = 0; i < 7; i++) cell(w * 7 + i)]),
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
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Text(_mode == 'day' ? s['scheduleDayTitle'] : s['scheduleTitle'], style: t.headlineSmall),
            const SizedBox(height: ZSpace.md),
            AvailabilityCard(
              api: widget.api,
              initialAvailable: _me!.available,
              onChanged: (updated) {
                if (mounted) setState(() => _me = updated);
              },
            ),
            const SizedBox(height: ZSpace.md),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 'day',
                  label: Text(
                    s['scheduleDay'],
                    key: const Key('schedule-mode-day'),
                  ),
                ),
                ButtonSegment(
                  value: 'week',
                  label: Text(
                    s['scheduleWeek'],
                    key: const Key('schedule-mode-week'),
                  ),
                ),
                ButtonSegment(
                  value: 'month',
                  label: Text(
                    s['scheduleMonth'],
                    key: const Key('schedule-mode-month'),
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() {
                _mode = v.first;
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
                      '${formatDay(s.lang, weekDays.first)} — ${formatDay(s.lang, weekDays.last)}',
                      key: const Key('week-range'),
                      textAlign: TextAlign.center,
                      style: t.titleSmall,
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
                        child: _DayChip(
                          key: Key('schedule-day-${d.day}-${d.month}'),
                          weekday: weekdayShort(s.lang, d.weekday),
                          day: d.day,
                          selected: _day(d) == _selected,
                          onTap: () => setState(() => _selected = _day(d)),
                        ),
                      ),
                    ),
                ],
              ),
            ] else
              _monthGrid(s, t, z),
            if (_mode != 'day') ...[
            const SizedBox(height: ZSpace.md),
            Text(
              '${s['dayJobs']}: ${formatDay(s.lang, _selected)}',
              style: t.titleMedium,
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
                  child: ZCard(
                    key: Key('schedule-job-${j.id}'),
                    onTap: () => _open(j),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: ZSpace.sm,
                          runSpacing: ZSpace.xs,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(j.serviceTitle, style: t.titleMedium),
                            ZStatusBadge(
                              kind: kindOf(j.status),
                              label: statusLabel(s, j.status),
                            ),
                          ],
                        ),
                        const SizedBox(height: ZSpace.xs),
                        Text(
                          '${formatWhen(s.lang, j.slot)} · ${j.address}',
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: ZSpace.md),
            _companyScheduleCard(s, t, z),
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
  });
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
            color: selected ? z.primaryContainer : z.card,
            borderRadius: BorderRadius.circular(ZSpace.radius),
            border: Border.all(color: selected ? z.primary : z.outline),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(
                  color: selected ? z.onPrimaryContainer : z.muted,
                  fontWeight: selected ? FontWeight.w700 : null,
                ),
              ),
              Text(
                '$day',
                style: t.titleSmall?.copyWith(
                  color: selected ? z.onPrimaryContainer : null,
                  fontWeight: selected ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
