import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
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
  String _mode = 'week'; // week | month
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
            Text(s['scheduleTitle'], style: t.headlineSmall),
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
            if (_mode == 'week') ...[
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
