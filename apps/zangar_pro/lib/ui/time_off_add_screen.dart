import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'schedule_widgets.dart';
import 'strings.dart';
import 'time_off_widgets.dart';

/// V3.1 «Новый период». The first tap on the calendar picks the start (a one-day period), the second the
/// end, a third starts over. The server alone decides which dates it accepts.
class TimeOffAddScreen extends StatefulWidget {
  const TimeOffAddScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<TimeOffAddScreen> createState() => _TimeOffAddScreenState();
}

class _TimeOffAddScreenState extends State<TimeOffAddScreen> {
  late DateTime _month = DateTime(CityTime.now().year, CityTime.now().month);
  DateTime? _start;
  DateTime? _end;
  bool _endChosen = false;
  bool _saving = false;

  /// `invalid_time_off`, `too_many_periods`, any other failure, or null.
  String? _errorCode;

  bool get _refusedDates => _errorCode == 'invalid_time_off';
  bool get _full => _errorCode == 'too_many_periods';

  void _pick(DateTime day) {
    if (_saving) return;
    setState(() {
      if (_start == null || _endChosen) {
        _start = _end = day;
        _endChosen = false;
      } else {
        _end = day;
        _endChosen = true;
      }
      if (!_full) _errorCode = null;
      if (day.month != _month.month || day.year != _month.year) _month = DateTime(day.year, day.month);
    });
  }

  void _changeDates() => setState(() {
    _start = _end = null;
    _endChosen = false;
    _errorCode = null;
  });

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _errorCode = null;
    });
    try {
      await widget.api.addTimeOff(_start!, _end!);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorCode = e is JobsApiException ? e.code : 'unknown';
      });
    }
  }

  @override
  Widget build(BuildContext context) => ScheduleTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final today = CityTime.now();
    String date(DateTime? d) => d == null ? '—' : formatTimeOffPeriod(s.lang, d, d, today);
    final message = _errorCode == null
        ? null
        : s[_refusedDates ? 'timeOffInvalid' : (_full ? 'timeOffLimit' : 'timeOffFailed')];
    return Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: s['timeOffNewTitle'],
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                TimeOffSummaryLine(key: const Key('time-off-start'), label: s['timeOffStart'], value: date(_start)),
                const SizedBox(height: 12),
                TimeOffSummaryLine(key: const Key('time-off-end'), label: s['timeOffEnd'], value: date(_end)),
                const SizedBox(height: 12),
                TimeOffCalendar(
                  month: _month,
                  start: _start,
                  end: _end,
                  onMonth: (m) => setState(() => _month = m),
                  onDay: _pick,
                ),
                const SizedBox(height: 12),
                if (message != null) ...[
                  TimeOffNotice(message, key: const Key('time-off-message'), announce: true),
                  const SizedBox(height: 12),
                ],
                if (_refusedDates)
                  TimeOffButton(
                    key: const Key('time-off-change'),
                    label: s['timeOffChangeDates'],
                    onPressed: _changeDates,
                  )
                else if (_full)
                  TimeOffButton(
                    key: const Key('time-off-back'),
                    label: s['timeOffBackToList'],
                    onPressed: () => Navigator.of(context).maybePop(),
                  )
                else
                  TimeOffButton(
                    key: const Key('time-off-save'),
                    label: s['timeOffSave'],
                    onPressed: _start == null || _saving ? null : _save,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
