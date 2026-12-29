import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_strings.dart';

/// Seven day boxes with their booking counts.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.from, required this.selected, required this.count, required this.onSelect});
  final DateTime from;
  final DateTime selected;
  final int Function(DateTime) count;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final names = BeautyStrings.of(context)['weekdays'].split(' ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _Cell(
                key: Key('week-day-$i'),
                top: names[i],
                day: DateUtils.addDaysToDate(from, i),
                bottom: _countText(count(DateUtils.addDaysToDate(from, i))),
                selected: DateUtils.isSameDay(selected, DateUtils.addDaysToDate(from, i)),
                onSelect: onSelect,
                bordered: true,
              ),
            ),
          ),
      ]),
    );
  }

  static String _countText(int n) => n == 0 ? '—' : '$n';
}

/// A month of whole weeks with booking counts.
class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.range, required this.selected, required this.count, required this.onSelect});
  final DateTimeRange range;
  final DateTime selected;
  final int Function(DateTime) count;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final names = s['weekdays'].split(' ');
    final days = range.duration.inDays + 1;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: z.card, border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(ZSpace.radius)),
      child: Column(children: [
        Row(children: [
          for (final name in names)
            Expanded(child: Center(child: Text(name, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: z.muted)))),
        ]),
        for (var week = 0; week < days ~/ 7; week++)
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(builder: (context) {
                  final date = DateUtils.addDaysToDate(range.start, week * 7 + i);
                  final n = count(date);
                  return _Cell(
                    key: Key('month-${date.month}-${date.day}'),
                    day: date,
                    bottom: n == 0 ? '' : '$n ${s['shortCount']}',
                    selected: DateUtils.isSameDay(selected, date),
                    faded: date.month != selected.month,
                    onSelect: onSelect,
                  );
                }),
              ),
          ]),
      ]),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.day, required this.bottom, required this.selected, required this.onSelect,
      this.top, this.faded = false, this.bordered = false});
  final DateTime day;
  final String? top;
  final String bottom;
  final bool selected;
  final bool faded;
  final bool bordered;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : (faded ? z.muted.withValues(alpha: .6) : z.ink);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(day),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : (bordered ? z.card : null),
            border: bordered && !selected ? Border.all(color: z.outline) : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: [
            if (top != null) Text(top!, style: TextStyle(color: fg, fontSize: 11)),
            Text('${day.day}', style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w700)),
            Text(bottom, maxLines: 1, style: TextStyle(color: fg, fontSize: 10)),
          ]),
        ),
      ),
    );
  }
}
