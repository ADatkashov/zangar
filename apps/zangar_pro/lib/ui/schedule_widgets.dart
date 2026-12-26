import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_palette.dart';

/// Local midnight of [d].
DateTime scheduleDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Jobs starting on [day], earliest first.
List<Job> jobsOnDay(List<Job> jobs, DateTime day) {
  final d = scheduleDay(day);
  return jobs.where((j) => scheduleDay(j.slot) == d).toList()
    ..sort((a, b) => a.slot.compareTo(b.slot));
}

class ScheduleDayChip extends StatelessWidget {
  const ScheduleDayChip({
    super.key,
    required this.weekday,
    required this.day,
    required this.selected,
    required this.onTap,
    this.weekend = false,
    this.semanticsLabel,
  });
  final bool weekend;

  /// Spoken instead of the drawn weekday and number.
  final String? semanticsLabel;
  final String weekday;
  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      container: true,
      button: true,
      label: semanticsLabel ?? '$weekday $day',
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: ExcludeSemantics(
          child: Container(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.xs,
            vertical: ZSpace.xs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? ProPalette.forest
                : (weekend
                      ? (Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF3A1D1D)
                            : const Color(0xFFFDEDEC))
                      : z.card),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? ProPalette.forest
                  : z.outline.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? ProPalette.weekendRed : z.muted),
                  fontWeight: selected || weekend ? FontWeight.w700 : null,
                ),
              ),
              Text(
                '$day',
                style: t.titleMedium?.copyWith(
                  color: selected
                      ? Colors.white
                      : (weekend ? ProPalette.weekendRed : null),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

/// Day / Week / Month switch of refs 56-58: grey track, selected segment deep emerald with white text.
class ScheduleModeSwitch extends StatelessWidget {
  const ScheduleModeSwitch({
    super.key,
    required this.mode,
    required this.labels,
    required this.onChanged,
  });
  final String mode;
  final Map<String, String> labels;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF242A30) : const Color(0xFFE9E9EB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final e in labels.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: mode == e.key,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: mode == e.key
                          ? ProPalette.forest
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    // large text shrinks to fit: «Расписание» must never be cut
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        e.value,
                        key: Key('schedule-mode-${e.key}'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: mode == e.key ? Colors.white : z.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
