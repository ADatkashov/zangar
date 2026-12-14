import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';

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

class _Row {
  _Row(this.on, this.start, this.end);
  bool on;
  String start;
  String end;
}

class _SpecialistScheduleScreenState extends State<SpecialistScheduleScreen> {
  List<_Row>? _rows;
  bool _failed = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final days = await widget.api.specialistSchedule(widget.specialist.id);
      if (!mounted) return;
      setState(() => _rows = [
            for (var d = 1; d <= 7; d++)
              () {
                final w = days.where((x) => x.weekday == d);
                return w.isNotEmpty ? _Row(true, w.first.start, w.first.end) : _Row(false, '09:00', '18:00');
              }(),
          ]);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _pick(_Row r, bool start) async {
    final cur = (start ? r.start : r.end).split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
    if (t == null || !mounted) return;
    String p(int n) => n.toString().padLeft(2, '0');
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
      await widget.api.saveSpecialistSchedule(widget.specialist.id, [for (var i = 0; i < 7; i++) if (rows[i].on) WorkDay(weekday: i + 1, start: rows[i].start, end: rows[i].end)]);
      if (mounted) {
        setState(() {
          _busy = false;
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
      appBar: BizAppBar(title: Text(s['specialistScheduleTitle'])),
      body: _failed
          ? ZErrorState(key: const Key('spec-schedule-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                  Text(s['specialistScheduleHint'], style: t.bodyMedium?.copyWith(color: z.muted)),
                  const SizedBox(height: ZSpace.md),
                  for (var i = 0; i < 7; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: ZCard(
                        key: Key('spec-day-${i + 1}'),
                        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
                          Switch(key: Key('spec-day-on-${i + 1}'), value: rows[i].on, onChanged: (v) => setState(() => rows[i].on = v)),
                          SizedBox(width: 44, child: Text(days[i], style: t.titleSmall)),
                          if (rows[i].on) ...[
                            OutlinedButton(key: Key('spec-day-start-${i + 1}'), onPressed: () => _pick(rows[i], true), child: Text(rows[i].start)),
                            const Text('–'),
                            OutlinedButton(key: Key('spec-day-end-${i + 1}'), onPressed: () => _pick(rows[i], false), child: Text(rows[i].end)),
                          ] else
                            Text(s['dayOff'], style: t.bodyMedium?.copyWith(color: z.muted)),
                        ]),
                      ),
                    ),
                  if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: ZSpace.sm), child: Text(_message!, key: const Key('spec-schedule-message'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                  FilledButton(key: const Key('spec-schedule-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['save'])),
                ]),
    );
  }
}
