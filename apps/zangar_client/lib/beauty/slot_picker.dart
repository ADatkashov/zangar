import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatDayShort, formatTime, weekdayShort;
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
    this.onDayFull,
  });

  /// Free times of one day.
  final Future<List<BeautySlot>> Function(DateTime day) load;

  /// The earliest free start of the whole window, offered when a day is full. Null: not offered.
  final Future<String?> Function()? next;
  final List<String> serviceIds;
  final String? specialistId;

  /// Told whether the chosen day has no free time.
  final ValueChanged<bool>? onDayFull;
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
      widget.onDayFull?.call(_slots!.isEmpty);
      if (_slots!.isEmpty) await _loadNext(seq);
    } on BeautyException catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => _error = e);
      widget.onDayFull?.call(false);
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
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(text, style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (widget.serviceIds.isEmpty) return _note(context, s['bePickService']);
    final height = 72 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(
        builder: (context, box) => SizedBox(
        height: height.toDouble(),
        child: ListView.separated(
          key: const Key('slot-days'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: SlotPicker.windowDays,
          separatorBuilder: (_, _) => const SizedBox(width: 3),
          itemBuilder: (context, i) {
            final d = DateTime(_today.year, _today.month, _today.day + i);
            return Semantics(
              label: formatDayShort(s.lang, d),
              // Six days fill the width, as the frame draws them; the rest of the window scrolls.
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: (box.maxWidth - 40 - 5 * 3) / 6),
                child: BeautyChip(
                  key: Key('day-$i'),
                  subLabel: weekdayShort(s.lang, d),
                  label: '${d.day}',
                  filled: true,
                  selected: d == _day,
                  onTap: _open(d) ? () => _pickDay(d) : null,
                ),
              ),
            );
          },
        ),
      ),
      ),
      const SizedBox(height: 8),
      _times(context),
    ]);
  }

  /// V3.1 127:104919: no free time on the day, and the nearest day that has one.
  Widget _full(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final next = _next;
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    return Padding(
      key: const Key('slots-empty'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        ExcludeSemantics(child: Image.asset('assets/beauty/no_time.png', width: 350, height: 188, fit: BoxFit.contain)),
        const SizedBox(height: 16),
        Semantics(header: true, child: Text(s['beNoSlotsTitle'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink))),
        const SizedBox(height: 12),
        Text(
          [s['beNoSlots'], if (next != null) s['beNoSlotsNearest'].replaceAll('{t}', '${weekdayShort(s.lang, next)} ${formatDayShort(s.lang, next)}, ${formatTime(next)}')].join(' '),
          textAlign: TextAlign.center,
          style: muted,
        ),
        if (next != null) ...[
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('slots-next'),
            onPressed: () => _pickDay(DateTime(next.year, next.month, next.day)),
            child: Text(s['beGoToDay'].replaceAll('{d}', formatDay(s.lang, next)), textAlign: TextAlign.center),
          ),
        ],
      ]),
    );
  }

  Widget _times(BuildContext context) {
    final s = Strings.of(context);
    final slots = _slots;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_error!.offline ? errorText(s, _error!) : s['beSlotsFailed'], key: const Key('slots-error'), style: ZV31Text.body.copyWith(color: ZV31.of(context).dangerFg)),
          TextButton(key: const Key('slots-retry'), onPressed: _load, child: Text(s['retry'])),
        ]),
      );
    }
    if (slots == null) return const Center(key: Key('slots-loading'), child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    if (slots.isEmpty) return _full(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        // Four times in a row; large text may make them wider.
        builder: (context, box) => Wrap(spacing: 10, runSpacing: 4, children: [
          for (final slot in slots)
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: (box.maxWidth - 3 * 10) / 4),
              child: BeautyChip(
                key: Key('slot-${formatTime(slot.start)}'),
                label: formatTime(slot.start),
                filled: true,
                selected: widget.selected?.wire == slot.wire,
                onTap: () => widget.onSelected(slot),
              ),
            ),
        ]),
      ),
    );
  }
}
