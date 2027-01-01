import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'calendar_format.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

/// The week as a list: each day with its number of orders and how many still have no specialist.
class CalendarWeek extends StatelessWidget {
  const CalendarWeek({super.key, required this.day, required this.ordersOn, required this.workdays, required this.onDay, required this.onOpenDay});

  final DateTime day;
  final List<Order> Function(DateTime date) ordersOn;

  /// Weekdays of the company schedule; empty when there is none, then no day is called a day off.
  final Set<int> workdays;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final monday = mondayOf(day);
    final sunday = addDays(monday, 6);
    final names = shortWeekdays(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text('${dayAndMonth(s, monday)} – ${dayAndMonth(s, sunday)}', style: ZV31Text.subtitle.copyWith(color: z.ink))),
              IconButton(key: const Key('calendar-prev'), tooltip: s['v2PrevWeek'], onPressed: () => onDay(addDays(day, -7)), icon: const Icon(Icons.chevron_left)),
              IconButton(key: const Key('calendar-next'), tooltip: s['v2NextWeek'], onPressed: () => onDay(addDays(day, 7)), icon: const Icon(Icons.chevron_right)),
            ],
          ),
        ),
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const Divider(indent: 20, endIndent: 20),
          _row(context, addDays(monday, i), names[i]),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, DateTime date, String weekday) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final orders = ordersOn(date);
    final unassigned = orders.where((o) => o.specialistId == null).length;
    final summary = orders.isEmpty
        ? (workdays.isNotEmpty && !workdays.contains(date.weekday) ? s['calCompanyOff'] : s['calNoOrders'])
        : '${orders.length} ${activityOrdersWord(s, orders.length)} · '
              '${unassigned == 0 ? s['calWithStaff'] : s['calNoStaffCount'].replaceAll('{n}', '$unassigned')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ZV31ListRow(
        key: Key('calendar-week-row-${date.weekday}'),
        title: '$weekday, ${date.day}',
        subtitle: summary,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
          child: Icon(
            unassigned > 0 ? Icons.warning_amber_rounded : Icons.calendar_today_outlined,
            size: 20,
            color: unassigned > 0 ? z.warningFg : z.ink,
          ),
        ),
        onTap: () => onOpenDay(date),
      ),
    );
  }
}
