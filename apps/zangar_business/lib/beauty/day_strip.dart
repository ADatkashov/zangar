import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';

/// The next two weeks to pick a day of a visit from.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.selected, required this.onSelected});
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(CityTime.now());
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (var i = 0; i < 14; i++)
          _DayBox(
            key: Key('date-$i'),
            date: DateUtils.addDaysToDate(today, i),
            selected: DateUtils.isSameDay(selected, DateUtils.addDaysToDate(today, i)),
            onTap: () => onSelected(DateUtils.addDaysToDate(today, i)),
          ),
      ]),
    );
  }
}

/// Free starts as chips.
class SlotChips extends StatelessWidget {
  const SlotChips({super.key, required this.slots, required this.selected, required this.onSelected});
  final List<DateTime> slots;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    if (slots.isEmpty) return Text(s['noSlots'], key: const Key('no-slots'));
    String clockOf(DateTime t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
    return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
      for (final t in slots)
        ChoiceChip(
          key: Key('slot-${clockOf(t)}'),
          showCheckmark: false,
          label: Text(clockOf(t)),
          labelStyle: ZV31Text.bodyStrong.copyWith(color: selected == t ? z.onPrimary : z.ink),
          labelPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: WidgetStatePropertyAll(selected == t ? z.primary : z.surface),
          side: BorderSide(color: selected == t ? z.primary : z.controlBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusControl)),
          selected: selected == t,
          onSelected: (_) => onSelected(t),
        ),
    ]);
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
    final z = ZV31.of(context);
    final fg = selected ? z.onPrimary : z.ink;
    final radius = BorderRadius.circular(z.radiusControl);
    final full = MaterialLocalizations.of(context).formatFullDate(date);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: full,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? z.primary : z.surface,
              border: Border.all(color: selected ? z.primary : z.controlBorder),
              borderRadius: radius,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(BeautyStrings.of(context)['weekdays'].split(' ')[date.weekday - 1],
                  style: ZV31Text.micro.copyWith(color: selected ? fg : z.inkMuted)),
              Text('${date.day}', style: ZV31Text.section.copyWith(color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}
