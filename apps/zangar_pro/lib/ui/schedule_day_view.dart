import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'schedule_day_row.dart';
import 'schedule_format.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

/// V3.1 day view: the days of the week, the working hours of the chosen day, its orders, who owns
/// the schedule and the way to the history.
class ScheduleDayView extends StatelessWidget {
  const ScheduleDayView({
    super.key,
    required this.selected,
    required this.jobs,
    required this.companyDays,
    required this.onSelect,
    required this.onOpenJob,
    required this.onOpenCompanyHours,
    required this.onOpenHistory,
    required this.onOpenTimeOff,
  });

  final DateTime selected;

  /// Jobs of [selected], sorted by start time.
  final List<Job> jobs;

  /// The working days ([workingDays]); null when the schedule could not be read.
  final List<ProScheduleDay>? companyDays;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<Job> onOpenJob;
  final VoidCallback onOpenCompanyHours;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenTimeOff;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final hours = companyHoursLabel(s, companyDays, selected.weekday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: ScheduleDayStrip(selected: selected, onSelect: onSelect),
        ),
        const SizedBox(height: 8),
        Wrap(
          key: const Key('day-label'),
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(hours ?? '', style: muted),
            Text(formatOrdersCount(s, jobs.length), style: muted),
          ],
        ),
        const SizedBox(height: 8),
        if (jobs.isEmpty)
          Padding(
            key: const Key('schedule-empty'),
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(s['noJobsDay'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          )
        else
          for (final j in jobs) ScheduleDayRow(key: Key('schedule-job-${j.id}'), job: j, onTap: () => onOpenJob(j)),
        const SizedBox(height: 8),
        ScheduleNotice(
          key: const Key('open-work-schedule'),
          icon: Icons.apartment_outlined,
          text: s['scheduleCompanySets'],
          onTap: onOpenCompanyHours,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('schedule-history'),
          onPressed: onOpenHistory,
          style: FilledButton.styleFrom(
            backgroundColor: z.primarySoft,
            foregroundColor: z.onPrimarySoft,
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.search, size: 20),
          label: Text(s['scheduleHistory'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        ZV31ListRow(
          key: const Key('open-time-off'),
          icon: ZV31Glyph.checkCircle,
          title: s['timeOffTitle'],
          subtitle: s['timeOffEntryNote'],
          onTap: onOpenTimeOff,
        ),
      ],
    );
  }
}

/// «Рабочее время 09:00–19:00» of one weekday; null when the company set no days or they are unknown.
String? companyHoursLabel(Strings s, List<ProScheduleDay>? days, int weekday) {
  if (days == null || days.isEmpty) return null;
  final day = days.where((d) => d.weekday == weekday).firstOrNull;
  return day == null ? s['closedDay'] : '${s['workingTime']} ${day.start}–${day.end}';
}

/// Monday to Sunday of the chosen week, six chips to a screen width; the week arrows sit just past
/// both ends of the strip.
class ScheduleDayStrip extends StatelessWidget {
  const ScheduleDayStrip({super.key, required this.selected, required this.onSelect});
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  static const _gap = 4.0;
  static const _arrow = 48.0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final monday = DateTime(selected.year, selected.month, selected.day - selected.weekday + 1);
    Widget arrow(String key, String label, IconData icon, int days) => SizedBox(
      width: _arrow,
      child: IconButton(
        key: Key(key),
        tooltip: s[label],
        onPressed: () => onSelect(DateTime(selected.year, selected.month, selected.day + days)),
        icon: Icon(icon),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final chip = ((width - 5 * _gap) / 6).clamp(48.0, 64.0);
        final overflow = selected.weekday * (chip + _gap) - _gap - width;
        return _Strip(
          key: ValueKey('$monday-${overflow > 0 ? selected.weekday : 0}-$width'),
          offset: _arrow + _gap + (overflow > 0 ? overflow : 0),
          children: [
            arrow('day-prev-week', 'a11yPrevWeek', Icons.chevron_left, -7),
            for (var i = 0; i < 7; i++) ...[
              const SizedBox(width: _gap),
              SizedBox(width: chip, child: _chip(s, DateTime(monday.year, monday.month, monday.day + i))),
            ],
            const SizedBox(width: _gap),
            arrow('day-next-week', 'a11yNextWeek', Icons.chevron_right, 7),
          ],
        );
      },
    );
  }

  Widget _chip(Strings s, DateTime d) => ScheduleDayChip(
    key: Key('schedule-day-${d.day}-${d.month}'),
    weekday: weekdayShort(s.lang, d.weekday),
    day: d.day,
    semanticsLabel: formatWeekdayDate(s.lang, d),
    selected: d == selected,
    onTap: () => onSelect(d),
  );
}

class _Strip extends StatefulWidget {
  const _Strip({super.key, required this.offset, required this.children});
  final double offset;
  final List<Widget> children;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  late final _controller = ScrollController(initialScrollOffset: widget.offset, keepScrollOffset: false);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      child: Row(children: widget.children),
    ),
  );
}
