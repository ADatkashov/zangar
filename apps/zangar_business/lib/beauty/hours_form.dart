import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Seven weekdays: a switch for working, tap the row to set the hours.
class HoursForm extends StatefulWidget {
  const HoursForm({super.key, required this.days, required this.save});
  final List<WorkingDay> days;
  final Future<void> Function(List<WorkingDay>) save;

  @override
  State<HoursForm> createState() => _HoursFormState();
}

class _HoursFormState extends State<HoursForm> {
  late final Map<int, WorkingDay> _days = {for (final d in widget.days) d.weekday: d};
  bool _busy = false;

  static String _two(TimeOfDay t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
  static TimeOfDay _time(String v) => TimeOfDay(hour: int.parse(v.substring(0, 2)), minute: int.parse(v.substring(3, 5)));

  Future<void> _edit(WorkingDay day) async {
    final start = await showTimePicker(context: context, initialTime: _time(day.start));
    if (start == null || !mounted) return;
    final end = await showTimePicker(context: context, initialTime: _time(day.end));
    if (end == null || !mounted) return;
    final next = WorkingDay(day.weekday, _two(start), _two(end));
    if (next.end.compareTo(next.start) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(BeautyStrings.of(context)['endAfterStart'])));
      return;
    }
    setState(() => _days[day.weekday] = next);
  }

  /// 1 January 2024 was a Monday.
  String _name(BuildContext context, int weekday) {
    final full = MaterialLocalizations.of(context).formatFullDate(DateTime(2024, 1, weekday));
    return capitalized(full.split(',').first);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.sm),
          child: RefCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (var weekday = 1; weekday <= 7; weekday++)
                ListTile(
                  key: Key('day-$weekday'),
                  title: Text(_name(context, weekday)),
                  subtitle: Text(_days[weekday] == null ? s['dayOff'] : '${_days[weekday]!.start}–${_days[weekday]!.end}'),
                  onTap: _days[weekday] == null ? null : () => _edit(_days[weekday]!),
                  trailing: Switch(
                    key: Key('day-switch-$weekday'),
                    value: _days[weekday] != null,
                    onChanged: (on) => setState(() =>
                        on ? _days[weekday] = WorkingDay(weekday, '10:00', '20:00') : _days.remove(weekday)),
                  ),
                ),
            ]),
          ),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('save-hours'),
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      await widget.save([for (var d = 1; d <= 7; d++) if (_days[d] != null) _days[d]!]);
                      if (mounted) setState(() => _busy = false);
                    },
              child: Text(s['save']),
            ),
          ),
        ),
      ),
    ]);
  }
}
