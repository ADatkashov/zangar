import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Working days and hours of the company. Only the days that are switched on can be booked; with every day off the schedule is cleared and
/// each service keeps its own hours.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _Row {
  _Row(this.on, this.start, this.end);
  bool on;
  String start;
  String end;
}

class _ScheduleScreenState extends State<ScheduleScreen> with LiveReload<ScheduleScreen> {
  List<_Row>? _rows;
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
                return w.isNotEmpty ? _Row(true, w.first.start, w.first.end) : _Row(days.isEmpty && d <= 5, '09:00', '18:00');
              }(),
          ]);
    } catch (_) {
      if (mounted) setState(() => _failed = _rows == null);
    }
  }

  Future<void> _pick(_Row r, bool start) async {
    final cur = (start ? r.start : r.end).split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
    if (t == null || !mounted) return;
    String p(int n) => n.toString().padLeft(2, '0');
    _dirty = true;
    setState(() => start ? r.start = '${p(t.hour)}:${p(t.minute)}' : r.end = '${p(t.hour)}:${p(t.minute)}');
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final rows = _rows!;
    for (final r in rows) {
      if (r.on && r.end.compareTo(r.start) <= 0) {
        setState(() => _message = s['scheduleInvalid']);
        return;
      }
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.saveSchedule([for (var i = 0; i < 7; i++) if (rows[i].on) WorkDay(weekday: i + 1, start: rows[i].start, end: rows[i].end)]);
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final rows = _rows;
    final days = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    return Scaffold(
      appBar: BizAppBar(title: Text(s['scheduleTitle'])),
      body: _failed
          ? ZErrorState(key: const Key('schedule-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                  Text(s['scheduleHint'], style: t.bodyMedium?.copyWith(color: z.muted)),
                  const SizedBox(height: ZSpace.md),
                  for (var i = 0; i < 7; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: ZCard(
                        key: Key('day-${i + 1}'),
                        child: ExcludeFocus(excluding: !PartnerAccessScope.of(context).canWriteSchedule, child: IgnorePointer(ignoring: !PartnerAccessScope.of(context).canWriteSchedule, child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
                          Switch(key: Key('day-on-${i + 1}'), value: rows[i].on, onChanged: (v) => setState(() {
                            _dirty = true;
                            rows[i].on = v;
                          })),
                          SizedBox(width: 44, child: Text(days[i], style: t.titleSmall)),
                          if (rows[i].on) ...[
                            OutlinedButton(key: Key('day-start-${i + 1}'), onPressed: () => _pick(rows[i], true), child: Text(rows[i].start)),
                            const Text('–'),
                            OutlinedButton(key: Key('day-end-${i + 1}'), onPressed: () => _pick(rows[i], false), child: Text(rows[i].end)),
                          ] else
                            Text(s['dayOff'], style: t.bodyMedium?.copyWith(color: z.muted)),
                        ]))),
                      ),
                    ),
                  if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: ZSpace.sm), child: Text(_message!, key: const Key('schedule-message'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                  if (PartnerAccessScope.of(context).canWriteSchedule) FilledButton(key: const Key('schedule-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['save'])),
                ]),
    );
  }
}
