import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'calendar/calendar_model.dart';

/// Time the specialist takes no bookings: an absence, or a few hours blocked from the calendar ([masters], [day]).
class TimeOffSheet extends StatefulWidget {
  const TimeOffSheet(
      {super.key, required this.api, this.specialistId, this.specialistName, this.masters = const [], this.day, this.from, this.to});
  final BeautyApi api;
  final String? specialistId;

  /// Named under the title when the specialist cannot be changed here.
  final String? specialistName;
  final List<Specialist> masters;
  final DateTime? day;

  /// A free window to block.
  final DateTime? from;
  final DateTime? to;

  @override
  State<TimeOffSheet> createState() => _TimeOffSheetState();
}

class _TimeOffSheetState extends State<TimeOffSheet> {
  late String? _master = widget.specialistId ?? widget.masters.firstOrNull?.id;
  late DateTime _from = widget.from ?? _start();
  late DateTime _to = widget.to ??
      (widget.day == null ? DateUtils.dateOnly(_from).add(const Duration(hours: 20)) : _from.add(const Duration(hours: 1)));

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

  /// A block from the calendar keeps its day and asks the time only; an absence asks both.
  Future<DateTime?> _pick(DateTime initial) async {
    if (widget.day != null) {
      final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
      return time == null ? null : DateTime(initial.year, initial.month, initial.day, time.hour, time.minute);
    }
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
    final ok =
        await beautyRun(context, () => widget.api.addTimeOff(_master!, _from, _to, reason.isEmpty ? null : reason));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  Widget _when(String key, String label, DateTime value, ValueChanged<DateTime> set) {
    final date = MaterialLocalizations.of(context).formatShortMonthDay(value);
    final timeOnly = widget.day != null && DateUtils.isSameDay(value, _from);
    return SalonLabeled(
      label,
      OutlinedButton(
        key: Key(key),
        style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 14)),
        onPressed: () async {
          final picked = await _pick(value);
          if (picked != null && mounted) setState(() => set(picked));
        },
        child: Text(timeOnly ? clock(value) : '$date, ${clock(value)}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final block = widget.day != null;
    final valid = _to.isAfter(_from);
    final master = widget.masters.where((m) => m.id == _master).firstOrNull;
    final chosen = master == null ? widget.specialistName : shortName(master.name, [for (final m in widget.masters) m.name]);
    final date = zDayMonth(_from, Localizations.localeOf(context).languageCode);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        SalonSheetTitle(s[block ? 'blockTime' : 'addTimeOff'],
            subtitle: [?chosen, if (block) date].join(' · ')),
        // A free window already names the specialist.
        if (widget.specialistId == null && widget.masters.length > 1)
          SalonChips(
            key: const Key('time-off-master'),
            keys: [for (final m in widget.masters) Key('time-off-master-${m.id}')],
            labels: [for (final m in widget.masters) m.name],
            selected: {widget.masters.indexWhere((m) => m.id == _master)},
            onSelected: (i) => setState(() => _master = widget.masters[i].id),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: _when('time-off-from', s['fromWhen'], _from, (v) => _from = v)),
          Expanded(child: _when('time-off-to', s['toWhen'], _to, (v) => _to = v)),
        ]),
        if (!valid) Text(s['endAfterStart'], style: TextStyle(color: ZV31.of(context).dangerFg)),
        SalonLabeled(s['reason'], TextField(key: const Key('time-off-reason'), controller: _reason, maxLength: 120,
            decoration: const InputDecoration(counterText: ''))),
        FilledButton(
            key: const Key('save-time-off'),
            onPressed: _busy || !valid ? null : _save,
            child: Text(s[block ? 'blockTime' : 'add'])),
      ]),
    );
  }
}
