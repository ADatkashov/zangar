import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// Schedule tab: own assigned jobs by day/week plus the availability switch.
/// The corporate working schedule itself is set by the company in ZANGAR Business and is not
/// editable (or even readable) from Pro — the screen says so instead of inventing rows.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  ProMe? _me;
  List<Job> _jobs = const [];
  Object? _error;
  bool _loading = true;
  late DateTime _selected = _day(DateTime.now());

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
      if (!mounted) return;
      setState(() {
        _me = me;
        _jobs = jobs;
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
            Row(
              children: [
                IconButton(
                  key: const Key('week-prev'),
                  tooltip: s['scheduleWeek'],
                  onPressed: () => setState(
                    () =>
                        _selected = _selected.subtract(const Duration(days: 7)),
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
            ZCard(
              key: const Key('work-schedule-note'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: z.muted),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Text(s['workScheduleNote'], style: t.bodyMedium),
                  ),
                ],
              ),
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
