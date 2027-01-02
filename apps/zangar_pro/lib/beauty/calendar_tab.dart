import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/schedule_day_view.dart' show ScheduleDayStrip;
import '../ui/schedule_widgets.dart' show ScheduleNotice;
import '../ui/strings.dart' show formatDay, weekdayShort;
import 'hours.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2_theme.dart';
import 'visit_row.dart';
import 'workspaces.dart';

/// «Расписание»: the specialist's visits by day (frame 127:204245) or week (127:204261).
class BeautyCalendarTab extends StatefulWidget {
  const BeautyCalendarTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyCalendarTab> createState() => _BeautyCalendarTabState();
}

class _BeautyCalendarTabState extends State<BeautyCalendarTab> {
  bool _week = false;
  DateTime _day = dateOf(CityTime.now());

  /// The working hours only word an empty day: without them the visits are still shown.
  Future<BeautyHours?> _hours() async {
    try {
      return await BeautyHours.read(widget.beauty.api, (await widget.beauty.api.me()).partnerId);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // A week before the default history window is read on its own.
    final monday = weekStart(_day);
    final now = CityTime.now();
    final floor = DateTime(now.year, now.month, now.day - BeautyProApi.historyDays);
    final from = monday.isBefore(floor) ? monday : null;
    return BeautyV31Theme(
      child: BeautyLoad<(List<Appointment>, BeautyHours?)>(
        key: ValueKey(from),
        load: () => beautyBoth(
          widget.beauty.api.appointments(
            from: from,
            to: from == null ? null : DateTime(from.year, from.month, from.day + 6),
          ),
          _hours(),
        ),
        changes: widget.beauty.changes,
        builder: (context, data, _) => _body(context, data.$1, data.$2),
      ),
    );
  }

  Widget _body(BuildContext context, List<Appointment> all, BeautyHours? hours) {
    final s = BeautyStrings.of(context);
    return BeautyList(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ZV31Segmented<bool>(
          segments: {false: s['day'], true: s['week']},
          selected: _week,
          keyOf: (week) => Key(week ? 'calendar-week' : 'calendar-day'),
          onSelected: (week) => setState(() => _week = week),
        ),
        const SizedBox(height: 8),
        if (_week) ..._weekList(context, s, all, hours) else ..._dayList(context, s, all),
      ],
    );
  }

  List<Widget> _dayList(BuildContext context, BeautyStrings s, List<Appointment> all) {
    final z = ZV31.of(context);
    final visits = visitsOn(all, _day);
    return [
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: ScheduleDayStrip(selected: _day, onSelect: (d) => setState(() => _day = d)),
      ),
      const SizedBox(height: 8),
      if (visits.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            s['noVisitsDay'],
            textAlign: TextAlign.center,
            style: ZV31Text.body.copyWith(color: z.inkMuted),
          ),
        ),
      for (final v in visits) ...[
        VisitRow(
          key: Key('block-${v.id}'),
          beauty: widget.beauty,
          visit: v,
          subtitle: '${visitRowStatus(s, v.status)} · ${v.minutes} ${s['minutes']}',
        ),
        const SizedBox(height: 8),
      ],
      ScheduleNotice(key: const Key('calendar-note'), icon: Icons.apartment_outlined, text: s['calendarNote']),
    ];
  }

  /// One row a day, Monday to Sunday; a tap opens the day.
  List<Widget> _weekList(BuildContext context, BeautyStrings s, List<Appointment> all, BeautyHours? hours) {
    final monday = weekStart(_day);
    return [
      for (var i = 0; i < 7; i++) ...[
        _weekRow(s, all, hours, DateTime(monday.year, monday.month, monday.day + i)),
        const SizedBox(height: 8),
      ],
    ];
  }

  Widget _weekRow(BeautyStrings s, List<Appointment> all, BeautyHours? hours, DateTime d) {
    final count = visitsOn(all, d).length;
    final away = hours?.absence(d);
    final value = count > 0
        ? s.plural('visitCount', count)
        : hours?.dayOff(d.weekday) ?? false
        ? s['dayOff']
        : away != null
        ? [s['timeOff'], if (away.isNotEmpty) away].join(' ')
        : s['noVisitsDay'];
    return ZV31ListRow(
      key: Key('week-day-${d.weekday}'),
      title: '${weekdayShort(s.lang, d.weekday)}, ${formatDay(s.lang, d)}',
      trailing: value,
      onTap: () => setState(() {
        _day = d;
        _week = false;
      }),
    );
  }
}
