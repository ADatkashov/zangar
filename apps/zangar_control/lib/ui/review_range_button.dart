import 'package:material_ui/material_ui.dart';

import 'localization/wire_strings.dart';

DateTime? reviewRangeFrom(DateTimeRange? r) => r == null ? null : DateTime(r.start.year, r.start.month, r.start.day);

/// Exclusive upper bound: the start of the day after the last selected day.
DateTime? reviewRangeTo(DateTimeRange? r) => r == null ? null : DateTime(r.end.year, r.end.month, r.end.day + 1);

/// Period picker of a review list; tapping while a range is set clears it.
class ReviewRangeButton extends StatelessWidget {
  const ReviewRangeButton({super.key, required this.range, required this.onChanged});
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onChanged;

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final r = range;
    return IconButton(
      key: const Key('rv-range'),
      tooltip: r == null ? w['rvPeriod'] : '${wireDate(r.start)} – ${wireDate(r.end)} (${w['rvPeriodClear']})',
      isSelected: r != null,
      icon: const Icon(Icons.calendar_today_outlined),
      selectedIcon: const Icon(Icons.event_busy),
      onPressed: () async {
        if (r != null) return onChanged(null);
        final now = DateTime.now();
        final picked = await showDateRangePicker(context: context, firstDate: DateTime(now.year - 3), lastDate: DateTime(now.year + 1, 12, 31));
        if (picked != null) onChanged(picked);
      },
    );
  }
}
