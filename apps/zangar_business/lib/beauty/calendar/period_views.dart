import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_strings.dart';

/// A scrolling strip of days that opens on the day before the chosen one, as in BZ-V3-144.
class DayScroller extends StatefulWidget {
  const DayScroller({super.key, required this.selected, required this.onSelect});
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  static const back = 14, ahead = 45;

  @override
  State<DayScroller> createState() => _DayScrollerState();
}

class _DayScrollerState extends State<DayScroller> {
  final _controller = ScrollController();
  final _first = GlobalKey();
  late final DateTime _from = DateUtils.addDaysToDate(widget.selected, -DayScroller.back);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _first.currentContext?.findRenderObject();
      // Only the strip's own position: the page must not scroll.
      if (mounted && box != null) _controller.position.ensureVisible(box);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final names = BeautyStrings.of(context)['weekdays'].split(' ');
    return SingleChildScrollView(
      key: const Key('day-strip'),
      controller: _controller,
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 8, children: [
        for (var i = 0; i <= DayScroller.back + DayScroller.ahead; i++)
          Builder(builder: (context) {
            final date = DateUtils.addDaysToDate(_from, i);
            return KeyedSubtree(
              key: i == DayScroller.back - 1 ? _first : null,
              child: ZV31DayChip(
                key: Key('day-${date.month}-${date.day}'),
                weekday: names[date.weekday - 1],
                day: '${date.day}',
                selected: DateUtils.isSameDay(widget.selected, date),
                onTap: () => widget.onSelect(date),
              ),
            );
          }),
      ]),
    );
  }
}

/// Bars of the bookings of each day of a week.
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.from, required this.count, required this.onSelect});
  final ValueChanged<DateTime> onSelect;
  final DateTime from;
  final int Function(DateTime) count;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final names = BeautyStrings.of(context)['weekdays'].split(' ');
    final values = [for (var i = 0; i < 7; i++) count(DateUtils.addDaysToDate(from, i))];
    final top = values.fold(1, math.max);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (i, value) in values.indexed)
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                key: Key('week-bar-${i + 1}'),
                onTap: () => onSelect(DateUtils.addDaysToDate(from, i)),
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
            ),
          ),
        ),
    ]);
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
  const _Cell({super.key, required this.day, required this.selected, required this.onSelect, this.dot = false, this.faded = false});
  final DateTime day;
  final bool dot;
  final bool selected;
  final bool faded;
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
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: selected ? z.primary : null,
            borderRadius: radius,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${day.day}', style: ZV31Text.body.copyWith(color: fg)),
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
