import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

class TimeOffSheet extends StatefulWidget {
  const TimeOffSheet({super.key, required this.api, required this.specialistId});
  final BeautyApi api;
  final String specialistId;

  @override
  State<TimeOffSheet> createState() => _TimeOffSheetState();
}

class _TimeOffSheetState extends State<TimeOffSheet> {
  late DateTime _from = DateUtils.addDaysToDate(DateUtils.dateOnly(CityTime.now()), 1).add(const Duration(hours: 9));
  late DateTime _to = DateUtils.dateOnly(_from).add(const Duration(hours: 20));
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final today = DateUtils.dateOnly(CityTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateUtils.addDaysToDate(today, 365),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    return time == null ? null : DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final reason = _reason.text.trim();
    final ok = await beautyRun(
        context, () => widget.api.addTimeOff(widget.specialistId, _from, _to, reason.isEmpty ? null : reason));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final valid = _to.isAfter(_from);
    Widget when(String key, String label, DateTime value, ValueChanged<DateTime> set) => ListTile(
          key: Key(key),
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          subtitle: Text('${day(context, value)}, ${clock(value)}'),
          trailing: const Icon(Icons.event),
          onTap: () async {
            final picked = await _pick(value);
            if (picked != null && mounted) setState(() => set(picked));
          },
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s['addTimeOff'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          when('time-off-from', s['fromWhen'], _from, (v) => _from = v),
          when('time-off-to', s['toWhen'], _to, (v) => _to = v),
          if (!valid) Text(s['endAfterStart'], style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextField(controller: _reason, maxLength: 120, decoration: InputDecoration(labelText: s['reason'])),
          const SizedBox(height: ZSpace.sm),
          FilledButton(key: const Key('save-time-off'), onPressed: _busy || !valid ? null : _save, child: Text(s['save'])),
        ]),
      ),
    );
  }
}
