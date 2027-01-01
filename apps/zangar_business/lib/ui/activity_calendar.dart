import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

/// The seven day cards of the week (BZ-V3-081); a day without working hours is muted and says so.
class ActivityWeekStrip extends StatelessWidget {
  const ActivityWeekStrip({
    super.key,
    required this.weekStart,
    required this.selectedDay,
    required this.isWorking,
    required this.onSelect,
  });
  final DateTime weekStart;
  final DateTime? selectedDay;
  final bool Function(DateTime) isWorking;
  final ValueChanged<DateTime> onSelect;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Builder(
            builder: (context) {
              final day = DateUtils.addDaysToDate(weekStart, i);
              final selected = selectedDay == day;
              final working = isWorking(day);
              final keyDate = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
              final color = selected ? z.onPrimary : (working ? z.ink : z.inkMuted);
              final shape = RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(z.radiusControl),
                side: selected ? BorderSide.none : BorderSide(color: working ? z.controlBorder : z.divider),
              );
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Semantics(
                    selected: selected,
                    child: Material(
                      color: selected ? z.primary : (working ? z.surface : z.surfaceAlt),
                      shape: shape,
                      child: InkWell(
                        key: Key('activity-week-day-$keyDate'),
                        customBorder: shape,
                        onTap: () => onSelect(day),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            children: [
                              Text(labels[i], style: ZV31Text.micro.copyWith(color: selected ? z.onPrimary : z.inkMuted)),
                              const SizedBox(height: 2),
                              FittedBox(child: Text('${day.day}', style: ZV31Text.section.copyWith(color: color))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class ActivityMonthGrid extends StatelessWidget {
  const ActivityMonthGrid({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.byDay,
    required this.onSelect,
  });
  final DateTime month;
  final DateTime? selectedDay;
  final Map<DateTime, List<Order>> byDay;
  final ValueChanged<DateTime> onSelect;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);

    final firstWeekday = DateTime(month.year, month.month).weekday; // 1=Mon..7=Sun
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    String p2(int n) => n.toString().padLeft(2, '0');
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 1; i < firstWeekday; i++) const SizedBox.shrink(),
        for (var day = 1; day <= daysInMonth; day++)
          Builder(
            builder: (context) {
              final date = DateTime(month.year, month.month, day);
              final count = byDay[date]?.length ?? 0;
              final selected = selectedDay == date;
              return InkWell(
                key: Key('activity-day-${month.year}-${p2(month.month)}-${p2(day)}'),
                onTap: () => onSelect(date),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? colors.primary : Colors.transparent),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: selected ? colors.onPrimary : colors.ink,
                            fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        if (count > 0)
                          Text(
                            '$count',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: selected ? colors.onPrimary : colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
