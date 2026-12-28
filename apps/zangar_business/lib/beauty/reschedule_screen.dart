import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'appointment.dart';
import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'salon.dart';

/// Picks a new date, master and free server slot.
class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({super.key, required this.api, required this.visit});
  final BeautyApi api;
  final Appointment visit;

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> {
  late DateTime _date = DateUtils.dateOnly(CityTime.now());
  late String? _master = widget.visit.specialistId;
  DateTime? _slot;
  bool _busy = false;

  Future<(List<Specialist>, List<DateTime>)> _load() async {
    final masters = await widget.api.specialists();
    final slots = await widget.api.freeSlots(widget.visit, _date, specialistId: _master);
    return (masters.where((m) => m.active && !m.restricted).toList(), slots);
  }

  Future<void> _move() async {
    setState(() => _busy = true);
    final ok = await beautyRun(context, () => widget.api.reschedule(widget.visit, _slot!, specialistId: _master));
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _slot = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final v = widget.visit;
    final slot = _slot;
    final material = MaterialLocalizations.of(context);
    final today = DateUtils.dateOnly(CityTime.now());
    return BeautyPage(
      title: s['rescheduleTitle'],
      subtitle: v.number,
      bottom: FilledButton(
        key: const Key('reschedule-apply'),
        onPressed: slot == null || _busy ? null : _move,
        child: Text(slot == null ? s['reschedule'] : '${s['moveTo']} ${material.formatShortMonthDay(slot)}, ${clock(slot)}'),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, 0),
          child: RefCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['now'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
              Text('${day(context, v.start)} · ${clock(v.start)}–${clock(v.end)}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(v.specialistName ?? s['noMaster'], style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.xs),
          child: Text(s['newDate'], style: Theme.of(context).textTheme.titleSmall),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
          child: Row(children: [
            for (var i = 0; i < 14; i++)
              _DayBox(
                key: Key('date-$i'),
                date: DateUtils.addDaysToDate(today, i),
                selected: DateUtils.isSameDay(_date, DateUtils.addDaysToDate(today, i)),
                onTap: () => setState(() {
                  _date = DateUtils.addDaysToDate(today, i);
                  _slot = null;
                }),
              ),
          ]),
        ),
        Expanded(
          child: BeautyLoad<(List<Specialist>, List<DateTime>)>(
            key: ValueKey('$_date $_master'),
            load: _load,
            builder: (context, data, _) {
              final (masters, slots) = data;
              return BeautyList(children: [
                Text(s['freeTime'], style: Theme.of(context).textTheme.titleSmall),
                if (slots.isEmpty) Text(s['noSlots'], key: const Key('no-slots')),
                Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
                  for (final t in slots)
                    ChoiceChip(
                      key: Key('slot-${clock(t)}'),
                      showCheckmark: false,
                      label: Text(clock(t)),
                      selected: _slot == t,
                      onSelected: (_) => setState(() => _slot = t),
                    ),
                ]),
                DropdownButtonFormField<String>(
                  initialValue: masters.any((m) => m.id == _master) ? _master : null,
                  decoration: InputDecoration(labelText: s['master']),
                  items: [for (final m in masters) DropdownMenuItem(value: m.id, child: Text(m.name))],
                  onChanged: (id) => setState(() {
                    _master = id;
                    _slot = null;
                  }),
                ),
                if (v.status == 'accepted') BeautyNote(s['reacceptNote']),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// Weekday over the day number.
class _DayBox extends StatelessWidget {
  const _DayBox({super.key, required this.date, required this.selected, required this.onTap});
  final DateTime date;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final z = ZangarColors.of(context);
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final full = MaterialLocalizations.of(context).formatFullDate(date);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        label: full,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : scheme.surface,
              border: Border.all(color: selected ? scheme.primary : z.outline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(BeautyStrings.of(context)['weekdays'].split(' ')[date.weekday - 1],
                  style: TextStyle(color: fg, fontSize: 12)),
              Text('${date.day}', style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      ),
    );
  }
}
