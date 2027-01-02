import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

/// The day strip of BZ-V3-081: `V3/DayChip` days scrolled sideways, opening with the
/// day before the selected one. Other weeks are reached by scrolling.
class ActivityDayStrip extends StatefulWidget {
  const ActivityDayStrip({super.key, required this.selectedDay, required this.onSelect});
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelect;

  @override
  State<ActivityDayStrip> createState() => _ActivityDayStripState();
}

class _ActivityDayStripState extends State<ActivityDayStrip> {
  /// Days reachable on either side of the day the strip was opened with.
  static const _span = 366;
  static const _gap = 8.0;

  late final DateTime _anchor = widget.selectedDay;
  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    final scaler = MediaQuery.textScalerOf(context);
    final width = math.max(56.0, scaler.scale(28) + 20);
    final height = math.max(68.0, scaler.scale(16 + 24) + 22);
    _controller ??= ScrollController(initialScrollOffset: (_span - 1) * (width + _gap));
    return SizedBox(
      height: height,
      child: ListView.builder(
        key: const Key('activity-day-strip'),
        controller: _controller,
        scrollDirection: Axis.horizontal,
        itemExtent: width + _gap,
        itemCount: 2 * _span + 1,
        itemBuilder: (context, i) {
          final day = DateUtils.addDaysToDate(_anchor, i - _span);
          final keyDate = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
          return Padding(
            padding: const EdgeInsets.only(right: _gap),
            child: ZV31DayChip(
              key: Key('activity-week-day-$keyDate'),
              weekday: labels[day.weekday - 1],
              day: '${day.day}',
              selected: DateUtils.isSameDay(day, widget.selectedDay),
              onTap: () => widget.onSelect(day),
            ),
          );
        },
      ),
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
