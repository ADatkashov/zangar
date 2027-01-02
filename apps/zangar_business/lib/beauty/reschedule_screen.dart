import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'day_strip.dart';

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
    return BeautyPage(
      title: s['rescheduleTitle'],
      bottom: FilledButton(
        key: const Key('reschedule-apply'),
        onPressed: slot == null || _busy ? null : _move,
        child: Text(slot == null ? s['reschedule'] : '${s['moveTo']} ${material.formatShortMonthDay(slot)}, ${clock(slot)}'),
      ),
      body: BeautyLoad<(List<Specialist>, List<DateTime>)>(
        key: ValueKey('$_date $_master'),
        load: _load,
        builder: (context, data, _) {
          final (masters, slots) = data;
          final z = ZV31.of(context);
          final now = DateUtils.isSameDay(v.start, CityTime.now()) ? s['today'].toLowerCase() : day(context, v.start);
          return BeautyList(children: [
            Text(
                '${s['now']}: $now, ${clock(v.start)}–${clock(v.end)} · ${v.specialistName ?? s['noMaster']}',
                style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            DayStrip(selected: _date, onSelected: (d) => setState(() {
              _date = d;
              _slot = null;
            })),
            SalonSection(s['freeTime']),
            SlotChips(slots: slots, selected: _slot, onSelected: (t) => setState(() => _slot = t)),
            SalonLabeled(
              s['master'],
              DropdownButtonFormField<String>(
                initialValue: masters.any((m) => m.id == _master) ? _master : null,
                items: [for (final m in masters) DropdownMenuItem(value: m.id, child: Text(m.name))],
                onChanged: (id) => setState(() {
                  _master = id;
                  _slot = null;
                }),
              ),
            ),
            if (v.status == 'accepted') Text(s['reacceptNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]);
        },
      ),
    );
  }
}
