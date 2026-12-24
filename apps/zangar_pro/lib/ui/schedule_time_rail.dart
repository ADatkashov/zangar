import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'job_card.dart' show hhmm;

/// One timeline entry of refs 57/58: start time, dot on a vertical rail, then the card.
class ScheduleTimeRail extends StatelessWidget {
  const ScheduleTimeRail({
    super.key,
    required this.time,
    required this.color,
    required this.last,
    required this.child,
  });
  final DateTime time;
  final Color color;
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 46,
          child: Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                hhmm(time),
                maxLines: 1,
                style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Column(
          children: [
            Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.only(top: 14),
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            if (!last)
              Container(width: 2, height: 64, color: z.outline.withValues(alpha: 0.7)),
          ],
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// An hour without a starting order on the ref 58 grid.
class ScheduleHourTick extends StatelessWidget {
  const ScheduleHourTick({super.key, required this.hour});
  final int hour;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: 28 * MediaQuery.textScalerOf(context).scale(1),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${'$hour'.padLeft(2, '0')}:00',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted),
                ),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Container(
              width: 11,
              alignment: Alignment.center,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: z.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hours shown around the day's orders: one before the first start to the last end.
(int, int) scheduleHourRange(List<(DateTime, DateTime?)> slots) {
  var from = 23, to = 0;
  for (final (start, end) in slots) {
    final last = end != null && end.day == start.day ? end.hour : start.hour;
    if (start.hour - 1 < from) from = start.hour - 1;
    if (last > to) to = last;
  }
  return (from < 0 ? 0 : from, to);
}
