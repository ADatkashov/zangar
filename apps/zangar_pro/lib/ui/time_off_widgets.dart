import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// «11 января», «11–13 января», «30 января – 2 февраля»; a year is added when it is not [today]'s.
String formatTimeOffPeriod(String lang, DateTime start, DateTime end, DateTime today) {
  String day(DateTime d) => d.year == today.year ? zDayMonth(d, lang) : '${zDayMonth(d, lang)} ${d.year}';
  if (DateUtils.isSameDay(start, end)) return day(start);
  if (DateUtils.isSameMonth(start, end)) return '${start.day}–${day(end)}';
  return '${day(start)} – ${day(end)}';
}

/// `V3/NoticeLine` of the days-off frames.
class TimeOffNotice extends StatelessWidget {
  const TimeOffNotice(this.text, {super.key, this.announce = false});
  final String text;

  /// Set for the outcome of an action, so that a screen reader says it.
  final bool announce;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      container: true,
      liveRegion: announce,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(
          children: [
            ZV31Icon(ZV31Glyph.wallet, size: 20, color: z.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The full-width primary button of the frames.
class TimeOffButton extends StatelessWidget {
  const TimeOffButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// `V3/SummaryLine`: a muted label and its value at the other end; wraps at large text.
class TimeOffSummaryLine extends StatelessWidget {
  const TimeOffSummaryLine({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
            Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ],
        ),
      ),
    );
  }
}

/// `V3/DatePicker`: one month, Monday first, the days from [start] to [end] filled. The frame draws a
/// still month; the two arrows are what lets the specialist reach another one.
class TimeOffCalendar extends StatelessWidget {
  const TimeOffCalendar({
    super.key,
    required this.month,
    required this.start,
    required this.end,
    required this.onMonth,
    required this.onDay,
  });

  /// First day of the shown month.
  final DateTime month;
  final DateTime? start;
  final DateTime? end;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final leading = month.weekday - 1;
    final weeks = (leading + DateUtils.getDaysInMonth(month.year, month.month) + 6) ~/ 7;
    return Container(
      // no top padding: the 48 px arrows of the header give the title its place in the frame
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
      decoration: BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusSheet)),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      monthLabel(s.lang, month),
                      key: const Key('time-off-month'),
                      style: ZV31Text.subtitle.copyWith(color: z.ink),
                    ),
                  ),
                ),
                _arrow(z, 'time-off-prev', s['a11yPrevMonth'], Icons.chevron_left, -1),
                _arrow(z, 'time-off-next', s['a11yNextMonth'], Icons.chevron_right, 1),
              ],
            ),
            ExcludeSemantics(
              child: Row(
                spacing: 4,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Text(
                        // 1 January 2024 was a Monday
                        _weekday(s.lang, DateTime(2024, 1, 1 + i)),
                        textAlign: TextAlign.center,
                        style: ZV31Text.micro.copyWith(color: z.inkMuted),
                      ),
                    ),
                ],
              ),
            ),
            for (var w = 0; w < weeks; w++) ...[
              const SizedBox(height: 8),
              Row(
                spacing: 4,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(child: _cell(s, z, DateTime(month.year, month.month, 1 - leading + w * 7 + i))),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The shared weekday names; the English frames abbreviate them to two letters.
  static String _weekday(String lang, DateTime date) {
    final name = zWeekdayShort(date, lang, capitalized: true);
    return lang == 'en' ? name.substring(0, 2) : name;
  }

  Widget _arrow(ZV31 z, String key, String label, IconData icon, int step) => IconButton(
    key: Key(key),
    tooltip: label,
    visualDensity: VisualDensity.compact,
    onPressed: () => onMonth(DateTime(month.year, month.month + step)),
    icon: Icon(icon, color: z.ink),
  );

  Widget _cell(Strings s, ZV31 z, DateTime date) {
    final inMonth = date.month == month.month;
    final from = start;
    final to = end;
    // an end before the start fills nothing, as in the invalid-range frame
    final selected = inMonth && from != null && to != null && !date.isBefore(from) && !date.isAfter(to);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${zDayMonth(date, s.lang)} ${date.year}',
      child: Material(
        color: selected ? z.primary : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          key: Key('time-off-day-${date.day}-${date.month}'),
          borderRadius: radius,
          onTap: () => onDay(date),
          child: SizedBox(
            height: 48,
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  '${date.day}',
                  style: (selected ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(
                    color: selected ? z.onPrimary : (inMonth ? z.ink : z.disabledInk),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
