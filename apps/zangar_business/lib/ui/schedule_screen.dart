import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/orders_api.dart';
import 'strings.dart';
import 'v31_work_theme.dart';
import 'work_hours.dart';
import '../realtime/live_reload.dart';

/// Working days and hours of the company. Only the days that are switched on can be booked; with every day off the schedule is cleared and
/// each service keeps its own hours.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> with LiveReload<ScheduleScreen> {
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
      final days = await widget.api.schedule();
      if (!mounted || _dirty) return;
      setState(() => _rows = [
            for (var d = 1; d <= 7; d++)
              () {
                final w = days.where((x) => x.weekday == d);
                // no schedule yet: show a sensible default (Mon-Fri 09:00-18:00) that is only stored when the user saves
                return w.isNotEmpty ? HoursRow(true, w.first.start, w.first.end) : HoursRow(days.isEmpty && d <= 5, '09:00', '18:00');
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
      await widget.api.saveSchedule(HoursRow.toDays(rows));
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

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final rows = _rows;
    final canWrite = PartnerAccessScope.of(context).canWriteSchedule;
    final days = switch (s.lang) { 'kk' => weekdaysFullKk, 'en' => weekdaysFullEn, _ => weekdaysFullRu };
    return HoursScaffold(
      title: s['hoursTitle'],
      message: _message == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.xs),
              child: Text(_message!, key: const Key('schedule-message'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
      save: rows == null || !canWrite
          ? null
          : FilledButton(key: const Key('schedule-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['save'])),
      body: _failed
          ? ZErrorState(key: const Key('schedule-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : rows == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.xs),
              children: [
                Text(s['scheduleHint'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                const SizedBox(height: ZSpace.xs),
                for (var i = 0; i < 7; i++)
                  HoursTile(
                    key: Key('day-${i + 1}'),
                    name: days[i],
                    row: rows[i],
                    switchKey: Key('day-on-${i + 1}'),
                    startKey: Key('day-start-${i + 1}'),
                    endKey: Key('day-end-${i + 1}'),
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
