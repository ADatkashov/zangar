import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_day_row.dart';
import 'schedule_format.dart';
import 'strings.dart';
import 'schedule_widgets.dart';
import 'pro_palette.dart';

/// Month view (ref 56): month switcher, day grid and the legend.
class ScheduleMonthGrid extends StatelessWidget {
  const ScheduleMonthGrid({
    super.key,
    required this.cursor,
    required this.selected,
    required this.jobs,
    required this.companyDays,
    required this.onSelect,
    required this.onCursor,
  });

  final DateTime cursor;
  final DateTime selected;
  final List<Job> jobs;
  final List<ProScheduleDay>? companyDays;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onCursor;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final first = DateTime(cursor.year, cursor.month);
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final leading = first.weekday - 1;
    final totalCells = leading + daysInMonth;
    final weeks = (totalCells + 6) ~/ 7;
    final today = scheduleDay(CityTime.now());
    Widget cell(int index) {
      final dayNum = index - leading + 1;
      if (dayNum < 1 || dayNum > daysInMonth) {
        return const Expanded(child: SizedBox.shrink());
      }
      final date = DateTime(first.year, first.month, dayNum);
      final isSelected = date == selected;
      final dayJobs = jobsOnDay(jobs, date).length;
      final hasJobs = dayJobs > 0;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Semantics(
            container: true,
            button: true,
            selected: isSelected,
            label: [
              formatWeekdayDate(s.lang, date),
              if (hasJobs) formatOrdersCount(s, dayJobs),
            ].join(', '),
            child: AspectRatio(
            aspectRatio: 1.12,
            child: InkWell(
              key: Key('schedule-month-day-$dayNum-${first.month}'),
              borderRadius: BorderRadius.circular(ZSpace.radius),
              onTap: () => onSelect(date),
              child: ExcludeSemantics(
                child: Container(
                constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
                decoration: BoxDecoration(
                  color: isSelected
                      ? ProPalette.forest
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? ProPalette.forest
                        : (date == today ? z.outline : Colors.transparent),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: t.bodyMedium?.copyWith(
                        color: isSelected
                            ? Colors.white
                            : (date.weekday >= 6
                                  ? ProPalette.weekendRed
                                  : null),
                        fontWeight: isSelected || date == today
                            ? FontWeight.w700
                            : null,
                      ),
                    ),
                    if (hasJobs)
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? Colors.white
                              : ScheduleDayRow.green(Theme.of(context).brightness == Brightness.dark),
                        ),
                      ),
                  ],
                ),
                ),
              ),
            ),
          ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('month-prev'),
              tooltip: s['a11yPrevMonth'],
              onPressed: () => onCursor(DateTime(first.year, first.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                monthLabel(s.lang, first),
                key: const Key('month-range'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: zV31FontFamily,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              key: const Key('month-next'),
              tooltip: s['a11yNextMonth'],
              onPressed: () => onCursor(DateTime(first.year, first.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var wd = 1; wd <= 7; wd++)
                Expanded(
                  child: Text(
                    weekdayShort(s.lang, wd),
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(
                      color: wd >= 6 ? ProPalette.weekendRed : z.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.xs),
        for (var w = 0; w < weeks; w++)
          Row(children: [for (var i = 0; i < 7; i++) cell(w * 7 + i)]),
        const SizedBox(height: ZSpace.sm),
        ScheduleLegend(jobs: jobs, cursor: cursor, companyDays: companyDays),
      ],
    );
  }
}

/// Legend of ref 56: own orders this month / planned (not started yet) /
/// unavailable. The third entry (ref 56) is shown when the company schedule
/// is loaded: weekdays outside it are the unavailable days (red in the grid).
class ScheduleLegend extends StatelessWidget {
  const ScheduleLegend({
    super.key,
    required this.jobs,
    required this.cursor,
    required this.companyDays,
  });

  final List<Job> jobs;
  final DateTime cursor;
  final List<ProScheduleDay>? companyDays;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final inMonth = jobs
        .where(
          (j) => j.slot.year == cursor.year && j.slot.month == cursor.month,
        )
        .toList();
    final planned = inMonth
        .where(
          (j) =>
              j.status == JobStatus.assigned || j.status == JobStatus.accepted,
        )
        .length;
    Widget item(Color c, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: TextStyle(fontSize: 12, color: z.ink)),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: z.outline.withValues(alpha: 0.5)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 6,
        runSpacing: 6,
        children: [
          item(
            ScheduleDayRow.green(Theme.of(context).brightness == Brightness.dark),
            '${s['legendMine']} (${inMonth.length})',
          ),
          item(const Color(0xFF8FC2F5), '${s['legendPlanned']} ($planned)'),
          if (companyDays != null && companyDays!.isNotEmpty)
            item(const Color(0xFFB9BEC4), s['legendUnavailable']),
        ],
      ),
    );
  }
}
