import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Month title with week arrows and the seven days of the week, each with its number of orders.
class CalendarWeek extends StatelessWidget {
  const CalendarWeek({super.key, required this.day, required this.count, required this.onDay});
  final DateTime day;
  final int Function(DateTime date) count;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    final month = MaterialLocalizations.of(context).formatMonthYear(day);
    final names = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    void move(int days) => onDay(DateTime(day.year, day.month, day.day + days));
    return Column(children: [
      Row(children: [
        IconButton(key: const Key('calendar-prev'), tooltip: s['v2PrevWeek'], onPressed: () => move(-7), icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(month.isEmpty ? month : month[0].toUpperCase() + month.substring(1), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
        ),
        IconButton(key: const Key('calendar-next'), tooltip: s['v2NextWeek'], onPressed: () => move(7), icon: const Icon(Icons.chevron_right)),
      ]),
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(builder: (context) {
              final date = DateTime(monday.year, monday.month, monday.day + i);
              final selected = DateUtils.isSameDay(date, day);
              final n = count(date);
              final color = selected ? scheme.onPrimary : z.ink;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color: selected ? z.primary : z.card,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: selected ? z.primary : z.outline)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('week-day-$i'),
                    onTap: () => onDay(date),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Column(children: [
                          Text(names[i], style: t.bodySmall?.copyWith(color: color)),
                          Text('${date.day}', style: t.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
                          Text(n == 0 ? '—' : '$n', style: t.labelSmall?.copyWith(color: color)),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
      ]),
    ]);
  }
}
