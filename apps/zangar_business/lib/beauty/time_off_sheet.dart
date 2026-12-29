import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Time the specialist takes no bookings: an absence, or a few hours blocked from the calendar ([masters], [day]).
class TimeOffSheet extends StatefulWidget {
  const TimeOffSheet({super.key, required this.api, this.specialistId, this.masters = const [], this.day});
  final BeautyApi api;
  final String? specialistId;
  final List<Specialist> masters;
  final DateTime? day;

  @override
  State<TimeOffSheet> createState() => _TimeOffSheetState();
}

class _TimeOffSheetState extends State<TimeOffSheet> {
  late String? _master = widget.specialistId ?? widget.masters.firstOrNull?.id;
  late DateTime _from = _start();
  late DateTime _to = widget.day == null ? DateUtils.dateOnly(_from).add(const Duration(hours: 20)) : _from.add(const Duration(hours: 1));

  /// An absence starts tomorrow morning; a blocked slot on the chosen day, not in the past.
  DateTime _start() {
    final now = CityTime.now();
    final day = widget.day;
    if (day == null) return DateUtils.addDaysToDate(DateUtils.dateOnly(now), 1).add(const Duration(hours: 9));
    final hour = DateUtils.isSameDay(day, now) && now.hour >= 12 ? now.hour + 1 : 13;
    return DateUtils.dateOnly(day.isBefore(now) ? now : day).add(Duration(hours: hour));
  }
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
        context, () => widget.api.addTimeOff(_master!, _from, _to, reason.isEmpty ? null : reason));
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
          Text(s[widget.day == null ? 'addTimeOff' : 'blockTime'],
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          if (widget.masters.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            DropdownButtonFormField<String>(
              key: const Key('time-off-master'),
              initialValue: _master,
              isExpanded: true,
              decoration: InputDecoration(labelText: s['master']),
              items: [for (final m in widget.masters) DropdownMenuItem(value: m.id, child: Text(m.name))],
              onChanged: (v) => _master = v,
            ),
          ],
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
