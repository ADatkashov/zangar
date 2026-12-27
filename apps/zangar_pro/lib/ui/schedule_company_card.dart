import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_summary.dart';
import 'strings.dart';

/// Read-only corporate working schedule (the company owns it in ZANGAR Business).
class ScheduleCompanyCard extends StatelessWidget {
  const ScheduleCompanyCard({super.key, required this.days, required this.onOpen});

  final List<ProScheduleDay>? days;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final days = this.days;
    final byWeekday = <int, ProScheduleDay>{
      if (days != null)
        for (final d in days) d.weekday: d,
    };
    return ZCard(
      key: const Key('company-schedule'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(s['myWorkSchedule'], style: t.titleMedium),
          ),
          const SizedBox(height: ZSpace.sm),
          if (days != null && days.isNotEmpty) ...[
            WorkScheduleSummary(days: days),
            const Divider(height: ZSpace.md),
          ],
          if (days == null)
            Text(s['workScheduleNote'], style: t.bodyMedium)
          else if (days.isEmpty)
            Text(s['everyDayNote'], style: t.bodyMedium)
          else
            for (var wd = 1; wd <= 7; wd++) ...[
              MergeSemantics(
                child: Row(
                children: [
                  Expanded(
                    child: Text(weekdayShort(s.lang, wd), style: t.bodyMedium),
                  ),
                  Text(
                    byWeekday[wd] == null
                        ? s['closedDay']
                        : '${byWeekday[wd]!.start}–${byWeekday[wd]!.end}',
                    style: t.bodyMedium?.copyWith(
                      color: byWeekday[wd] == null ? z.muted : null,
                    ),
                  ),
                ],
              ),
              ),
              if (wd < 7) const Divider(height: ZSpace.sm),
            ],
          const SizedBox(height: ZSpace.sm),
          Text(
            s['workScheduleNote'],
            key: const Key('work-schedule-note'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
          TextButton.icon(
            key: const Key('open-work-schedule'),
            onPressed: onOpen,
            icon: const Icon(Icons.chevron_right),
            label: Text(s['openWorkSchedule']),
          ),
        ],
      ),
    );
  }

  /// Legend of ref 56: own orders this month / planned (not started yet) /
  /// unavailable. The third entry (ref 56) is shown when the company schedule
  /// is loaded: weekdays outside it are the unavailable days (red in the grid).
}
