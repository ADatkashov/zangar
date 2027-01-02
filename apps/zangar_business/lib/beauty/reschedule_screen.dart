import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'day_strip.dart';

/// Picks a new date and free server slot of the visit's specialist.
class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({super.key, required this.api, required this.visit, this.specialistId});
  final BeautyApi api;
  final Appointment visit;

  /// The specialist just chosen instead of the visit's own: the server takes a new one only with a new time.
  final String? specialistId;

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> {
  late DateTime _date = DateUtils.dateOnly(CityTime.now());
  late final String? _master = widget.specialistId ?? widget.visit.specialistId;
  DateTime? _slot;
  bool _busy = false;

  Future<List<DateTime>> _load() => widget.api.freeSlots(widget.visit, _date, specialistId: _master);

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
    final z = ZV31.of(context);
    final now = DateUtils.isSameDay(v.start, CityTime.now()) ? s['today'].toLowerCase() : day(context, v.start);
    return BeautyPage(
      title: s['rescheduleTitle'],
      bottom: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        child: FilledButton(
          key: const Key('reschedule-apply'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: slot == null || _busy ? null : _move,
          child: Text(slot == null ? s['reschedule'] : '${s['moveTo']} ${material.formatShortMonthDay(slot)}, ${clock(slot)}'),
        ),
      ),
      body: BeautyLoad<List<DateTime>>(
        key: ValueKey(_date),
        load: _load,
        builder: (context, slots, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          children: [
            Text('${s['now']}: $now, ${clock(v.start)}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 12),
            DayStrip(selected: _date, onSelected: (d) => setState(() {
              _date = d;
              _slot = null;
            })),
            const SizedBox(height: 12),
            ZV31SectionHeader(title: s['freeTime']),
            const SizedBox(height: 12),
            SlotChips(slots: slots, selected: _slot, onSelected: (t) => setState(() => _slot = t)),
            if (v.status == 'accepted') ...[
              const SizedBox(height: 12),
              Text(s['reacceptNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ],
        ),
      ),
    );
  }
}
