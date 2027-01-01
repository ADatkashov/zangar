import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';

/// The V3.1 work theme for a schedule screen whose host does not carry it. The app's own theme does,
/// and then this changes nothing.
class ScheduleTheme extends StatelessWidget {
  const ScheduleTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<ZV31>() != null) return child;
    return Theme(data: zangarV31Theme(ZV31Family.work, theme.brightness), child: child);
  }
}

/// Local midnight of [d].
DateTime scheduleDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Jobs starting on [day], earliest first.
List<Job> jobsOnDay(List<Job> jobs, DateTime day) {
  final d = scheduleDay(day);
  return jobs.where((j) => scheduleDay(j.slot) == d).toList()
    ..sort((a, b) => a.slot.compareTo(b.slot));
}

/// V3.1 DayChip: weekday over the day number, the chosen day filled.
class ScheduleDayChip extends StatelessWidget {
  const ScheduleDayChip({
    super.key,
    required this.weekday,
    required this.day,
    required this.selected,
    required this.onTap,
    this.semanticsLabel,
  });

  /// Spoken instead of the drawn weekday and number.
  final String? semanticsLabel;
  final String weekday;
  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      selected: selected,
      container: true,
      button: true,
      label: semanticsLabel ?? '$weekday $day',
      // its own Material: ink on the screen's would not be clipped by the scrolling strip
      child: Material(
        color: selected ? z.primary : z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? z.primary : z.controlBorder),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(weekday, maxLines: 1, style: ZV31Text.caption.copyWith(color: selected ? z.onPrimary : z.inkMuted)),
                  Text('$day', style: ZV31Text.section.copyWith(color: selected ? z.onPrimary : z.ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `V3/Segmented` for Day / Week / Month. The shared `ZV31Segmented` takes no keys, and the tests
/// and the DEV walker address each segment, so the same look is drawn here with keyed labels.
class ScheduleModeSwitch extends StatelessWidget {
  const ScheduleModeSwitch({super.key, required this.mode, required this.labels, required this.onChanged});
  final String mode;
  final Map<String, String> labels;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final e in labels.entries)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: mode == e.key,
                  inMutuallyExclusiveGroup: true,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onChanged(e.key),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(4),
                      decoration: mode == e.key
                          ? BoxDecoration(
                              color: z.surface,
                              borderRadius: radius,
                              border: Border.all(color: z.controlBorder),
                            )
                          : null,
                      // large text shrinks to fit: a segment name must never be cut
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          e.value,
                          key: Key('schedule-mode-${e.key}'),
                          maxLines: 1,
                          style: ZV31Text.label.copyWith(color: mode == e.key ? z.ink : z.inkMuted),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// «‹ title ›» above the week list and the month grid.
class SchedulePeriodHeader extends StatelessWidget {
  const SchedulePeriodHeader({
    super.key,
    required this.title,
    required this.titleKey,
    required this.previousKey,
    required this.previousLabel,
    required this.onPrevious,
    required this.nextKey,
    required this.nextLabel,
    required this.onNext,
  });
  final String title;
  final Key titleKey;
  final Key previousKey;
  final String previousLabel;
  final VoidCallback onPrevious;
  final Key nextKey;
  final String nextLabel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Row(
      children: [
        IconButton(key: previousKey, tooltip: previousLabel, onPressed: onPrevious, icon: Icon(Icons.chevron_left, color: z.ink)),
        Expanded(
          child: Text(title, key: titleKey, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
        ),
        IconButton(key: nextKey, tooltip: nextLabel, onPressed: onNext, icon: Icon(Icons.chevron_right, color: z.ink)),
      ],
    );
  }
}

/// `V3/NoticeLine`: an icon and one statement on a soft ground; tappable when [onTap] is given.
class ScheduleNotice extends StatelessWidget {
  const ScheduleNotice({super.key, required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 20, color: z.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.ink))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
