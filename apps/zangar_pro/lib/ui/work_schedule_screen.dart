import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'schedule_format.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

Future<void> openWorkScheduleScreen(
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

/// V3.1 «Мой рабочий график», read-only: the company owns the schedule in ZANGAR Business.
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
    setState(() => _days = days);
    widget.onMeChanged(me);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability},
    onRefresh: _refresh,
    child: ScheduleTheme(child: Builder(builder: _page)),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: s['myWorkSchedule'],
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              key: const Key('company-schedule'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: _loading ? const [LinearProgressIndicator()] : _schedule(context, s),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _schedule(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final days = _days;
    if (days == null || days.isEmpty) {
      return [
        Text(
          s[days == null ? 'workScheduleUnavailable' : 'everyDayNote'],
          key: const Key('work-schedule-empty'),
          style: ZV31Text.body.copyWith(color: z.ink),
        ),
      ];
    }
    Widget line(int weekday) {
      final day = days.where((d) => d.weekday == weekday).firstOrNull;
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(formatWeekdayName(s.lang, weekday), style: ZV31Text.body.copyWith(color: z.inkMuted)),
              ),
              Text(
                day == null ? s['closedDay'] : '${day.start}–${day.end}',
                style: ZV31Text.bodyStrong.copyWith(color: z.ink),
              ),
            ],
          ),
        ),
      );
    }

    return [
      for (var weekday = 1; weekday <= 7; weekday++) line(weekday),
      const SizedBox(height: 8),
      ScheduleNotice(
        key: const Key('work-schedule-note'),
        icon: Icons.apartment_outlined,
        text: s['scheduleReadOnly'],
      ),
    ];
  }
}
