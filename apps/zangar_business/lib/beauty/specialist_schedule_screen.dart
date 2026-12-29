import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// A specialist's own weekly hours and breaks. With no own days the salon's hours apply.
class SpecialistScheduleScreen extends StatefulWidget {
  const SpecialistScheduleScreen({super.key, required this.api, required this.specialist});
  final BeautyApi api;
  final Specialist specialist;

  @override
  State<SpecialistScheduleScreen> createState() => _SpecialistScheduleScreenState();
}

class _SpecialistScheduleScreenState extends State<SpecialistScheduleScreen> {
  final _days = <int, (String, String)>{};
  final _breaks = <WorkingDay>[];
  bool _busy = false;

  Future<bool> _load() async {
    final week = await widget.api.specialistSchedule(widget.specialist.id);
    _days
      ..clear()
      ..addEntries([for (final d in week.days) MapEntry(d.weekday, (d.start, d.end))]);
    _breaks
      ..clear()
      ..addAll(week.breaks);
    return true;
  }

  Future<String?> _pick(String initial) async {
    final parts = initial.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    return t == null ? null : '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
  }

  Widget _time(String key, String value, ValueChanged<String> set) => OutlinedButton(
        key: Key(key),
        onPressed: () async {
          final picked = await _pick(value);
          if (picked != null && mounted) setState(() => set(picked));
        },
        child: Text(value),
      );

  Future<void> _save() async {
    final s = BeautyStrings.of(context);
    final all = [for (final e in _days.entries) WorkingDay(e.key, e.value.$1, e.value.$2), ..._breaks];
    if (all.any((d) => d.end.compareTo(d.start) <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['endAfterStart'])));
      return;
    }
    setState(() => _busy = true);
    final days = [for (var d = 1; d <= 7; d++) if (_days[d] case final h?) WorkingDay(d, h.$1, h.$2)];
    final ok = await beautyRun(
        context, () => widget.api.saveSpecialistSchedule(widget.specialist.id, SpecialistSchedule(days, _breaks)));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final names = s['weekdays'].split(' ');
    return BeautyPage(
      title: s['masterSchedule'],
      subtitle: widget.specialist.name,
      bottom: FilledButton(key: const Key('master-schedule-save'), onPressed: _busy ? null : _save, child: Text(s['save'])),
      body: BeautyLoad<bool>(
        load: _load,
        refreshable: false,
        builder: (context, _, _) => BeautyList(children: [
          BeautyNote(s['ownHoursNote']),
          for (var d = 1; d <= 7; d++)
            BeautyCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Switch(
                    key: Key('own-day-$d'),
                    value: _days.containsKey(d),
                    onChanged: (on) => setState(() => on ? _days[d] = ('10:00', '19:00') : _days.remove(d)),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  SizedBox(width: 32, child: Text(names[d - 1], style: t.titleSmall)),
                  if (_days[d] case (final start, final end)) ...[
                    Expanded(child: _time('own-start-$d', start, (v) => _days[d] = (v, end))),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: _time('own-end-$d', end, (v) => _days[d] = (start, v))),
                  ],
                ]),
                for (var i = 0; i < _breaks.length; i++)
                  if (_breaks[i].weekday == d)
                    Padding(
                      padding: const EdgeInsets.only(top: ZSpace.sm),
                      child: Row(children: [
                        const Icon(Icons.free_breakfast_outlined),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: _time('break-start-$i', _breaks[i].start, (v) => _breaks[i] = WorkingDay(d, v, _breaks[i].end))),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: _time('break-end-$i', _breaks[i].end, (v) => _breaks[i] = WorkingDay(d, _breaks[i].start, v))),
                        IconButton(
                          key: Key('remove-break-$i'),
                          tooltip: s['remove'],
                          onPressed: () => setState(() => _breaks.removeAt(i)),
                          icon: const Icon(Icons.close),
                        ),
                      ]),
                    ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: Key('add-break-$d'),
                    icon: const Icon(Icons.add),
                    label: Text(s['addBreak']),
                    onPressed: () => setState(() => _breaks.add(WorkingDay(d, '13:00', '14:00'))),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
