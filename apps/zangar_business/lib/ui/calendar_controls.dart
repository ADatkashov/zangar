import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'calendar_format.dart';
import 'strings.dart';

enum CalendarMode { day, week, month }

/// «День / Неделя / Месяц».
class CalendarModeChips extends StatelessWidget {
  const CalendarModeChips({super.key, required this.mode, required this.onMode});
  final CalendarMode mode;
  final ValueChanged<CalendarMode> onMode;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final labels = [s['calDay'], s['calWeek'], s['calMonth']];
    return Wrap(
      spacing: ZSpace.xs,
      children: [
        for (final value in CalendarMode.values)
          Semantics(
            selected: value == mode,
            button: true,
            child: InkWell(
              key: Key('calendar-mode-${value.name}'),
              onTap: () => onMode(value),
              borderRadius: BorderRadius.circular(z.radiusChip),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: value == mode ? z.primarySoft : z.surface,
                    borderRadius: BorderRadius.circular(z.radiusChip),
                    border: Border.all(color: value == mode ? z.primary : z.controlBorder, width: value == mode ? 1.6 : 1),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(labels[value.index], style: ZV31Text.bodyStrong.copyWith(color: value == mode ? z.onPrimarySoft : z.ink)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The days of the selected week; the week arrows sit at the two ends of the strip. Key it by the day so
/// that the scroll position follows the selection.
class CalendarDayStrip extends StatefulWidget {
  const CalendarDayStrip({super.key, required this.day, required this.count, required this.onDay});
  final DateTime day;
  final int Function(DateTime date) count;
  final ValueChanged<DateTime> onDay;

  @override
  State<CalendarDayStrip> createState() => _CalendarDayStripState();
}

class _CalendarDayStripState extends State<CalendarDayStrip> {
  static const _width = 56.0, _gap = 8.0, _arrow = 48.0;

  /// The day before the selected one comes first, as in the design.
  late final _controller = ScrollController(initialScrollOffset: _arrow + _gap + (widget.day.weekday - 2).clamp(0, 6) * (_width + _gap));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _move(Key key, String label, IconData icon, int days) => SizedBox(
    width: _arrow,
    child: IconButton(key: key, tooltip: label, onPressed: () => widget.onDay(addDays(widget.day, days)), icon: Icon(icon)),
  );

  Widget _tile(BuildContext context, int index, DateTime date, String weekday) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final selected = DateUtils.isSameDay(date, widget.day);
    final color = selected ? z.onPrimary : z.inkMuted;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(z.radiusControl),
      side: BorderSide(color: selected ? z.primary : z.controlBorder),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: '$weekday ${dayAndMonth(s, date)}, ${widget.count(date)}',
      child: Material(
        color: selected ? z.primary : z.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('week-day-$index'),
          onTap: () => widget.onDay(date),
          child: SizedBox(
            width: _width,
            child: ExcludeSemantics(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(weekday, style: ZV31Text.caption.copyWith(color: color)),
                    Text('${date.day}', style: ZV31Text.section.copyWith(color: selected ? z.onPrimary : z.ink)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final names = shortWeekdays(s);
    final monday = mondayOf(widget.day);
    return SizedBox(
      height: 68,
      // The margin is outside the scroll view so that the week before never peeks in at the left edge.
      child: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 20),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _move(const Key('calendar-prev'), s['v2PrevWeek'], Icons.chevron_left, -7),
            for (var i = 0; i < 7; i++) ...[const SizedBox(width: _gap), _tile(context, i, addDays(monday, i), names[i])],
            const SizedBox(width: _gap),
            _move(const Key('calendar-next'), s['v2NextWeek'], Icons.chevron_right, 7),
          ],
          ),
        ),
      ),
    );
  }
}
