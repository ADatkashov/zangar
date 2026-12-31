import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'employee_activity_screen.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'v31_work_theme.dart';
import 'work_hours.dart';
import '../realtime/live_reload.dart';

/// Weekly working hours of one specialist. Only the days that are switched on restrict
/// assignment (the server refuses an out-of-hours assignment); with every day off the
/// personal restriction is cleared and only the company schedule and the on-shift switch apply.
class SpecialistScheduleScreen extends StatefulWidget {
  const SpecialistScheduleScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<SpecialistScheduleScreen> createState() => _SpecialistScheduleScreenState();
}

class _SpecialistScheduleScreenState extends State<SpecialistScheduleScreen> with LiveReload<SpecialistScheduleScreen> {
  List<HoursRow>? _rows;
  bool _failed = false;
  bool _busy = false;
  String? _message;

  /// Unsaved edits are never replaced by what another device saved.
  bool _dirty = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability};

  @override
  Future<void> liveReload() async {
    if (!_dirty && !_busy && _rows != null) await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final days = await widget.api.specialistSchedule(widget.specialist.id);
      if (!mounted || _dirty) return;
      setState(() => _rows = [
            for (var d = 1; d <= 7; d++)
              () {
                final w = days.where((x) => x.weekday == d);
                return w.isNotEmpty ? HoursRow(true, w.first.start, w.first.end) : HoursRow(false, '09:00', '18:00');
              }(),
          ]);
    } catch (_) {
      if (mounted) setState(() => _failed = _rows == null);
    }
  }

  Future<void> _pick(HoursRow r, bool start) async {
    final picked = await pickHour(context, start ? r.start : r.end);
    if (picked == null || !mounted) return;
    _dirty = true;
    setState(() => start ? r.start = picked : r.end = picked);
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final rows = _rows!;
    if (!HoursRow.valid(rows)) {
      setState(() => _message = s['scheduleInvalid']);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.saveSpecialistSchedule(widget.specialist.id, HoursRow.toDays(rows));
      if (mounted) {
        setState(() {
          _busy = false;
          _dirty = false;
          _message = s['scheduleSaved'];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = s['actionFailed'];
        });
      }
    }
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EmployeeActivityScreen(api: widget.api, specialist: widget.specialist)),
    );
  }

  /// Initials, name and specialty (with the state when not on shift); the calendar button opens the busy calendar.
  Widget _identity(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final person = widget.specialist;
    final state = !person.active ? s['inactive'] : (person.available ? null : s['offShift']);
    final note = [?person.specialtyFor(s.lang), ?state].join(' · ');
    return Padding(
      key: const Key('spec-identity'),
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
            child: Text(specialistInitials(person.name), textScaler: TextScaler.noScaling, style: ZV31Text.subtitle.copyWith(color: z.onPrimarySoft)),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(person.name, key: const Key('spec-identity-name'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (note.isNotEmpty) Text(note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
            ),
          ),
          IconButton(
            key: const Key('spec-open-activity'),
            tooltip: s['employeeActivityTitle'],
            onPressed: _openActivity,
            icon: Icon(Icons.calendar_month_outlined, color: z.primary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final rows = _rows;
    final canWrite = PartnerAccessScope.of(context).canWriteSchedule;
    final days = switch (s.lang) { 'kk' => weekdaysFullKk, 'en' => weekdaysFullEn, _ => weekdaysFullRu };
    return HoursScaffold(
      title: s['specialistHoursTitle'],
      message: _message == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.xs),
              child: Text(_message!, key: const Key('spec-schedule-message'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
      save: rows == null || !canWrite
          ? null
          : FilledButton(key: const Key('spec-schedule-save'), onPressed: _busy ? null : _save, child: Text(s['saveSchedule'])),
      body: _failed
          ? ZErrorState(key: const Key('spec-schedule-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : rows == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.xs),
              children: [
                _identity(context, s),
                for (var i = 0; i < 7; i++)
                  HoursTile(
                    key: Key('spec-day-${i + 1}'),
                    name: days[i],
                    row: rows[i],
                    switchKey: Key('spec-day-on-${i + 1}'),
                    startKey: Key('spec-day-start-${i + 1}'),
                    endKey: Key('spec-day-end-${i + 1}'),
                    onStart: canWrite ? () => _pick(rows[i], true) : null,
                    onEnd: canWrite ? () => _pick(rows[i], false) : null,
                    onToggle: canWrite
                        ? (v) => setState(() {
                            _dirty = true;
                            rows[i].on = v;
                          })
                        : null,
                  ),
              ],
            ),
    );
  }
}
