import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// A specialist's own weekly hours and breaks (BZ-V3-164): one compact row per day and one link to add a break. A
/// row opens that day's sheet with its hours and breaks. With no own days the salon's hours apply.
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

  /// "11:00–18:00 · перерыв 14:00–15:00", or a day off.
  String _summary(BeautyStrings s, int day) => [
        if (_days[day] case (final start, final end)) '$start–$end' else s['dayOff'],
        for (final b in _breaks)
          if (b.weekday == day) '${s['breakWord']} ${b.start}–${b.end}',
      ].join(' · ');

  /// 1 January 2024 was a Monday.
  String _name(int weekday) =>
      capitalized(MaterialLocalizations.of(context).formatFullDate(DateTime(2024, 1, weekday)).split(',').first);

  /// [day] null: the sheet of the "add a break" link, which asks for the day.
  Future<void> _open(int? day) => showSalonSheet<void>(
        context,
        builder: (_) => _DaySheet(
          day: day,
          days: _days,
          breaks: _breaks,
          dayName: _name,
          changed: () => setState(() {}),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['masterScheduleTitle'],
      bottom: FilledButton(key: const Key('master-schedule-save'), onPressed: _busy ? null : _save, child: Text(s['save'])),
      body: BeautyLoad<bool>(
        load: _load,
        refreshable: false,
        builder: (context, _, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s['ownHoursNote'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
            const SizedBox(height: 4),
            for (var d = 1; d <= 7; d++)
              SalonSwitchRow(
                key: Key('day-row-$d'),
                switchKey: Key('own-day-$d'),
                title: _name(d),
                subtitle: _summary(s, d),
                value: _days.containsKey(d),
                onTap: () => _open(d),
                onChanged: (on) => setState(() => on ? _days[d] = ('10:00', '19:00') : _days.remove(d)),
              ),
            TextButton.icon(
              key: const Key('add-break'),
              onPressed: () => _open(null),
              icon: const ZV31Icon(ZV31Glyph.plus, size: 20),
              label: Text(s['addBreak']),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One day's own hours and breaks. It edits the screen's week in place; nothing is sent until the week is saved.
class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.day, required this.days, required this.breaks, required this.dayName, required this.changed});
  final int? day;
  final Map<int, (String, String)> days;
  final List<WorkingDay> breaks;
  final String Function(int) dayName;
  final VoidCallback changed;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late int _day = widget.day ?? (widget.days.keys.toList()..sort()).firstOrNull ?? 1;

  void _change(VoidCallback edit) {
    setState(edit);
    widget.changed();
  }

  Widget _time(String key, String value, ValueChanged<String> set) => OutlinedButton(
        key: Key(key),
        onPressed: () async {
          final parts = value.split(':');
          final t = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
            builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
          );
          if (t != null && mounted) _change(() => set('${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}'));
        },
        child: Text(value),
      );

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final breaks = widget.breaks;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        SalonSheetTitle(widget.day == null ? s['addBreak'] : widget.dayName(_day)),
        if (widget.day == null)
          SalonChips(
            keys: [for (var d = 1; d <= 7; d++) Key('break-day-$d')],
            labels: [for (var d = 1; d <= 7; d++) widget.dayName(d)],
            selected: {_day - 1},
            onSelected: (i) => setState(() => _day = i + 1),
          ),
        if (widget.days[_day] case (final start, final end))
          Row(spacing: 8, children: [
            Expanded(child: _time('own-start-$_day', start, (v) => widget.days[_day] = (v, end))),
            Expanded(child: _time('own-end-$_day', end, (v) => widget.days[_day] = (start, v))),
          ]),
        for (var i = 0; i < breaks.length; i++)
          if (breaks[i].weekday == _day)
            Row(children: [
              Text(s['breakWord'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
              const SizedBox(width: 8),
              Expanded(child: _time('break-start-$i', breaks[i].start, (v) => breaks[i] = WorkingDay(_day, v, breaks[i].end))),
              const SizedBox(width: 8),
              Expanded(child: _time('break-end-$i', breaks[i].end, (v) => breaks[i] = WorkingDay(_day, breaks[i].start, v))),
              IconButton(
                key: Key('remove-break-$i'),
                tooltip: s['remove'],
                onPressed: () => _change(() => breaks.removeAt(i)),
                icon: const Icon(Icons.close),
              ),
            ]),
        TextButton.icon(
          key: const Key('sheet-add-break'),
          onPressed: () => _change(() => breaks.add(WorkingDay(_day, '13:00', '14:00'))),
          icon: const ZV31Icon(ZV31Glyph.plus, size: 20),
          label: Text(s['addBreak']),
        ),
        FilledButton(key: const Key('day-done'), onPressed: () => Navigator.of(context).pop(), child: Text(s['apply'])),
      ]),
    );
  }
}
