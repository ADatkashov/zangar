import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_strings.dart';

/// Seven day boxes; the chosen one is filled.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.from, required this.selected, required this.onSelect});
  final DateTime from;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final names = BeautyStrings.of(context)['weekdays'].split(' ');
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: _Cell(
              key: Key('week-day-$i'),
              top: names[i],
              day: DateUtils.addDaysToDate(from, i),
              selected: DateUtils.isSameDay(selected, DateUtils.addDaysToDate(from, i)),
              onSelect: onSelect,
              bordered: true,
            ),
          ),
        ),
    ]);
  }
}

/// Bars of the bookings of each day of a week.
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.from, required this.count});
  final DateTime from;
  final int Function(DateTime) count;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final names = BeautyStrings.of(context)['weekdays'].split(' ');
    final values = [for (var i = 0; i < 7; i++) count(DateUtils.addDaysToDate(from, i))];
    final top = values.fold(1, math.max);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return MergeSemantics(
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, value) in values.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$value', style: muted),
                const SizedBox(height: 4),
                Container(
                  height: math.max(4, 100 * value / top),
                  decoration: BoxDecoration(
                    color: value == 0 ? z.divider : z.primary,
                    borderRadius: BorderRadius.circular(z.radiusTag),
                  ),
                ),
                const SizedBox(height: 4),
                Text(names[i], style: muted),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// A month of whole weeks; a dot marks a day with bookings.
class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.range, required this.selected, required this.count, required this.onSelect});
  final DateTimeRange range;
  final DateTime selected;
  final int Function(DateTime) count;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final names = s['weekdays'].split(' ');
    final days = range.duration.inDays + 1;
    return Column(children: [
      Row(children: [
        for (final name in names)
          Expanded(child: Center(child: Text(name, style: ZV31Text.caption.copyWith(color: z.inkMuted)))),
      ]),
      for (var week = 0; week < days ~/ 7; week++)
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (context) {
                final date = DateUtils.addDaysToDate(range.start, week * 7 + i);
                return _Cell(
                  key: Key('month-${date.month}-${date.day}'),
                  day: date,
                  dot: count(date) > 0,
                  selected: DateUtils.isSameDay(selected, date),
                  faded: date.month != selected.month,
                  onSelect: onSelect,
                );
              }),
            ),
        ]),
    ]);
  }
}

class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.day, required this.selected, required this.onSelect, this.top, this.dot = false,
      this.faded = false, this.bordered = false});
  final DateTime day;
  final String? top;
  final bool dot;
  final bool selected;
  final bool faded;
  final bool bordered;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final fg = selected ? z.onPrimary : (faded ? z.inkMuted : z.ink);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: radius,
        onTap: () => onSelect(day),
        child: Container(
          constraints: BoxConstraints(minHeight: bordered ? 68 : 48),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: selected ? z.primary : null,
            border: bordered && !selected ? Border.all(color: z.controlBorder) : null,
            borderRadius: radius,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (top != null) Text(top!, style: ZV31Text.micro.copyWith(color: selected ? fg : z.inkMuted)),
            Text('${day.day}', style: (bordered ? ZV31Text.section : ZV31Text.body).copyWith(color: fg)),
            if (!bordered)
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(shape: BoxShape.circle, color: dot ? (selected ? z.onPrimary : z.primary) : null),
              ),
          ]),
        ),
      ),
    );
  }
}
