import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'calendar_format.dart';
import 'strings.dart';

/// The month grid: a dot marks the days with orders.
class CalendarMonth extends StatelessWidget {
  const CalendarMonth({super.key, required this.day, required this.count, required this.onDay});

  final DateTime day;
  final int Function(DateTime date) count;
  final ValueChanged<DateTime> onDay;

  /// The same day number in the neighbouring month, or its last day.
  DateTime _shift(int months) {
    final first = DateTime(day.year, day.month + months);
    final last = DateUtils.getDaysInMonth(first.year, first.month);
    return DateTime(first.year, first.month, day.day > last ? last : day.day);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final first = DateTime(day.year, day.month);
    final start = mondayOf(first);
    final weeks = ((first.weekday - 1 + DateUtils.getDaysInMonth(day.year, day.month)) / 7).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(monthAndYear(context, day), style: ZV31Text.section.copyWith(color: z.ink))),
              IconButton(key: const Key('calendar-prev'), tooltip: s['calPrevMonth'], onPressed: () => onDay(_shift(-1)), icon: const Icon(Icons.chevron_left)),
              IconButton(key: const Key('calendar-next'), tooltip: s['calNextMonth'], onPressed: () => onDay(_shift(1)), icon: const Icon(Icons.chevron_right)),
            ],
          ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final name in shortWeekdays(s))
                      Expanded(child: Center(child: Text(name, style: ZV31Text.caption.copyWith(color: z.inkMuted)))),
                  ],
                ),
                for (var week = 0; week < weeks; week++)
                  Row(children: [for (var i = 0; i < 7; i++) Expanded(child: _cell(context, addDays(start, week * 7 + i)))]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final selected = DateUtils.isSameDay(date, day);
    final inside = date.month == day.month;
    final n = count(date);
    final color = selected ? z.onPrimary : (inside ? z.ink : z.inkMuted);
    return Semantics(
      selected: selected,
      button: true,
      label: '${dayAndMonth(s, date)}, $n',
      child: InkWell(
        key: Key('calendar-date-${date.year}-${date.month}-${date.day}'),
        onTap: () => onDay(date),
        borderRadius: BorderRadius.circular(z.radiusControl),
        child: ExcludeSemantics(
          child: Container(
            height: MediaQuery.textScalerOf(context).scale(48),
            decoration: BoxDecoration(color: selected ? z.primary : null, borderRadius: BorderRadius.circular(z.radiusControl)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${date.day}', style: (selected ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: color)),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: n > 0 && inside ? (selected ? z.onPrimary : z.primary) : Colors.transparent),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
