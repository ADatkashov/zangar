import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_screen.dart';
import 'schedule_format.dart';
import 'schedule_week_strip.dart';
import 'schedule_widgets.dart';
import 'strings.dart';
import 'work_day_blocks.dart';

/// Opens ref 59. Resolves to the schedule mode to show when «Календарь» was chosen.
Future<String?> openWorkScheduleScreen(
  BuildContext context, {
  required JobsApi api,
  required ProMe me,
  required List<ProScheduleDay>? days,
  required ValueChanged<ProMe> onMeChanged,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute<String>(
    builder: (_) => WorkScheduleScreen(api: api, me: me, days: days, onMeChanged: onMeChanged),
  ),
);

/// «Мой рабочий график» (ref 59), read-only: the company owns the schedule in ZANGAR Business.
/// The contract has one start/end per weekday, so there are no break blocks.
class WorkScheduleScreen extends StatefulWidget {
  const WorkScheduleScreen({
    super.key,
    required this.api,
    required this.me,
    required this.days,
    required this.onMeChanged,
    this.loadDays = false,
  });
  final JobsApi api;
  final ProMe me;

  /// Null when the schedule could not be loaded.
  final List<ProScheduleDay>? days;
  final ValueChanged<ProMe> onMeChanged;

  /// The caller has no schedule yet (profile entry): fetch it here, behind a progress bar.
  final bool loadDays;

  @override
  State<WorkScheduleScreen> createState() => _WorkScheduleScreenState();
}

class _WorkScheduleScreenState extends State<WorkScheduleScreen> {
  DateTime _selected = scheduleDay(CityTime.now());
  late bool _available = widget.me.available;
  late List<ProScheduleDay>? _days = widget.days;
  late bool _loading = widget.loadDays;

  @override
  void initState() {
    super.initState();
    if (widget.loadDays) _load();
  }

  Future<void> _load() async {
    List<ProScheduleDay>? days;
    try {
      days = await widget.api.companySchedule();
    } catch (_) {
      days = null; // shown as unavailable
    }
    if (mounted) {
      setState(() {
        _days = days;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    if (_loading) return;
    final me = await widget.api.me();
    final days = await widget.api.companySchedule();
    if (!mounted) return;
    setState(() {
      _available = me.available;
      _days = days;
    });
    widget.onMeChanged(me);
  }

  Future<void> _tab(String tab) async {
    if (tab == 'calendar') return Navigator.of(context).pop('month');
    if (tab != 'availability') return;
    final me = await Navigator.of(context).push<ProMe>(
      MaterialPageRoute<ProMe>(
        builder: (_) => AvailabilityScreen(api: widget.api, initialAvailable: _available, management: true),
      ),
    );
    if (me == null || !mounted) return;
    setState(() => _available = me.available);
    widget.onMeChanged(me);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability},
    onRefresh: _refresh,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s['myWorkSchedule'],
          style: const TextStyle(fontFamily: zV31FontFamily, fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ScheduleModeSwitch(
            mode: 'schedule',
            labels: {
              'schedule': s['scheduleTitle'],
              'calendar': s['calendarTab'],
              'availability': s['availabilityTitle'],
            },
            onChanged: _tab,
          ),
          const SizedBox(height: ZSpace.sm),
          const CompanyOwnsScheduleCard(),
          if (_loading)
            const Padding(padding: EdgeInsets.only(top: ZSpace.md), child: LinearProgressIndicator())
          else
            ..._schedule(s, ZangarColors.of(context)),
        ],
      ),
    );
  }

  List<Widget> _schedule(Strings s, ZangarColors z) {
    final days = _days;
    if (days == null || days.isEmpty) {
      return [
        const SizedBox(height: ZSpace.md),
        ZCard(
          key: const Key('work-schedule-empty'),
          child: Text(s[days == null ? 'workScheduleUnavailable' : 'everyDayNote']),
        ),
      ];
    }
    return [
      const SizedBox(height: ZSpace.sm),
      ScheduleWeekStrip(selected: _selected, onSelect: (d) => setState(() => _selected = d)),
      const SizedBox(height: ZSpace.md),
      Semantics(
        header: true,
        child: Text(
          formatWeekdayDate(s.lang, _selected),
          style: TextStyle(fontFamily: zV31FontFamily, fontSize: 19, fontWeight: FontWeight.w800, color: z.ink),
        ),
      ),
      const SizedBox(height: ZSpace.sm),
      WorkDayBlocks(day: days.where((d) => d.weekday == _selected.weekday).firstOrNull),
      const SizedBox(height: ZSpace.sm),
      WorkScheduleCard(days: days),
    ];
  }
}
