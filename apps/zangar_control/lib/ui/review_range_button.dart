import 'package:material_ui/material_ui.dart';

import 'localization/wire_strings.dart';
import 'review_v31_parts.dart';

DateTime? reviewRangeFrom(DateTimeRange? r) => r == null ? null : DateTime(r.start.year, r.start.month, r.start.day);

/// Exclusive upper bound: the start of the day after the last selected day.
DateTime? reviewRangeTo(DateTimeRange? r) => r == null ? null : DateTime(r.end.year, r.end.month, r.end.day + 1);

/// Period picker of a review list; tapping while a range is set clears it.
class ReviewRangeButton extends StatelessWidget {
  const ReviewRangeButton({super.key, required this.range, required this.onChanged, this.chipLabel, this.labelKey});
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onChanged;

  /// Draws a labelled filter chip instead of the calendar icon; [labelKey] marks its text.
  final String? chipLabel;
  final Key? labelKey;

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final r = range;
    Future<void> pick() async {
      if (r != null) return onChanged(null);
      final now = DateTime.now();
      final picked = await showDateRangePicker(context: context, firstDate: DateTime(now.year - 3), lastDate: DateTime(now.year + 1, 12, 31));
      if (picked != null) onChanged(picked);
    }

    final tooltip = r == null ? w['rvPeriod'] : '${wireDate(r.start)} – ${wireDate(r.end)} (${w['rvPeriodClear']})';
    if (chipLabel != null) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          key: const Key('rv-range'),
          onTap: pick,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              widthFactor: 1,
              child: V31Pill(
                label: r == null ? chipLabel! : '${wireDate(r.start)} – ${wireDate(r.end)}',
                labelKey: labelKey,
                active: r != null,
                trailing: r == null ? Icons.expand_more : Icons.close,
              ),
            ),
          ),
        ),
      );
    }
    return IconButton(
      key: const Key('rv-range'),
      tooltip: tooltip,
      isSelected: r != null,
      icon: const Icon(Icons.calendar_today_outlined),
      selectedIcon: const Icon(Icons.event_busy),
      onPressed: pick,
    );
  }
}
