import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime, weekdayShort;
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// Days of the booking window and the free start times of the chosen one, as the server answers them.
class SlotPicker extends StatefulWidget {
  const SlotPicker({
    super.key,
    required this.load,
    required this.serviceIds,
    required this.specialistId,
    required this.selected,
    required this.onSelected,
    this.openWeekdays,
    this.next,
  });

  /// Free times of one day.
  final Future<List<BeautySlot>> Function(DateTime day) load;

  /// The earliest free start of the whole window, offered when a day is full. Null: not offered.
  final Future<String?> Function()? next;
  final List<String> serviceIds;
  final String? specialistId;
  final BeautySlot? selected;
  final ValueChanged<BeautySlot?> onSelected;

  /// ISO weekdays the salon works; other days are not offered. Null: every day.
  final Set<int>? openWeekdays;

  /// The server's booking window in days.
  static const windowDays = 60;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  late DateTime _day = _firstOpenDay();
  List<BeautySlot>? _slots;
  BeautyException? _error;
  int _seq = 0;
  DateTime? _next;

  static DateTime get _today {
    final now = CityTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool _open(DateTime d) => widget.openWeekdays?.contains(d.weekday) ?? true;

  DateTime _firstOpenDay() {
    for (var i = 0; i < 7; i++) {
      final d = DateTime(_today.year, _today.month, _today.day + i);
      if (_open(d)) return d;
    }
    return _today;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(SlotPicker old) {
    super.didUpdateWidget(old);
    if (old.serviceIds.join() != widget.serviceIds.join() || old.specialistId != widget.specialistId) _load();
  }

  Future<void> _load() async {
    if (!mounted || widget.serviceIds.isEmpty) return;
    final seq = ++_seq;
    setState(() {
      _slots = null;
      _error = null;
    });
    try {
      final list = await widget.load(_day);
      if (!mounted || seq != _seq) return;
      setState(() => _slots = [for (final s in list) if (s.available) s]);
      final chosen = widget.selected;
      if (chosen != null && !_slots!.any((s) => s.wire == chosen.wire)) widget.onSelected(null);
      _next = null;
      if (_slots!.isEmpty) await _loadNext(seq);
    } on BeautyException catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => _error = e);
    }
  }

  Future<void> _loadNext(int seq) async {
    try {
      final wire = await widget.next?.call();
      if (wire != null && mounted && seq == _seq) setState(() => _next = CityTime.parse(wire));
    } on BeautyException {
      // The hint is optional; the empty day is already said.
    }
  }

  void _pickDay(DateTime d) {
    setState(() => _day = d);
    widget.onSelected(null);
    _load();
  }

  Widget _note(BuildContext context, String text) => Padding(
        padding: EdgeInsets.symmetric(horizontal: context.hpx(37)),
        child: Text(text, style: zHomeText(size: context.hpx(28), color: ZHomeColors.of(context).hint, height: 1.35)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (widget.serviceIds.isEmpty) return _note(context, s['bePickService']);
    final u = context.hpx;
    final days = (u(120) < 60 ? 60 : u(120)) * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: days.toDouble(),
        child: ListView.separated(
          key: const Key('slot-days'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: u(37)),
          itemCount: SlotPicker.windowDays,
          separatorBuilder: (_, _) => SizedBox(width: u(12)),
          itemBuilder: (context, i) {
            final d = DateTime(_today.year, _today.month, _today.day + i);
            return BeautyChip(
              key: Key('day-$i'),
              subLabel: weekdayShort(s.lang, d),
              label: formatDayShort(s.lang, d),
              selected: d == _day,
              onTap: _open(d) ? () => _pickDay(d) : null,
            );
          },
        ),
      ),
      SizedBox(height: u(20)),
      _times(context),
    ]);
  }

  Widget _times(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final slots = _slots;
    if (_error != null) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: u(37)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_error!.offline ? errorText(s, _error!) : s['beSlotsFailed'], key: const Key('slots-error'), style: zHomeText(size: u(28), color: ZHomeColors.of(context).badge)),
          TextButton(key: const Key('slots-retry'), onPressed: _load, child: Text(s['retry'])),
        ]),
      );
    }
    if (slots == null) return const Center(key: Key('slots-loading'), child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    if (slots.isEmpty) {
      final next = _next;
      return Column(key: const Key('slots-empty'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        _note(context, s['beNoSlots']),
        if (next != null)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: u(37)),
            child: TextButton(
              key: const Key('slots-next'),
              onPressed: () => _pickDay(DateTime(next.year, next.month, next.day)),
              child: Text(s['beNextSlot'].replaceAll('{t}', '${formatDayShort(s.lang, next)}, ${formatTime(next)}')),
            ),
          ),
      ]);
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(37)),
      child: Wrap(spacing: u(14), runSpacing: u(14), children: [
        for (final slot in slots)
          BeautyChip(
            key: Key('slot-${formatTime(slot.start)}'),
            label: formatTime(slot.start),
            selected: widget.selected?.wire == slot.wire,
            onTap: () => widget.onSelected(slot),
          ),
      ]),
    );
  }
}
