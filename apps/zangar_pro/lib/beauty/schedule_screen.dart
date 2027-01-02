import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../ui/schedule_format.dart' show formatWeekdayName;
import '../ui/strings.dart' show formatDayLong;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// The specialist's schedule, read only (the salon edits it): own weekly hours, or the salon's when there are none,
/// with breaks and time off.
class BeautyScheduleScreen extends StatelessWidget {
  const BeautyScheduleScreen({super.key, required this.beauty, required this.partnerId});
  final BeautyWorkspace beauty;
  final String partnerId;

  Future<(ProSchedule, ProSalon)> _load() => beautyBoth(beauty.api.schedule(), beauty.api.salon(partnerId));

  @override
  Widget build(BuildContext context) {
    return BeautyPage(
      title: BeautyStrings.of(context)['mySchedule'],
      body: BeautyLoad<(ProSchedule, ProSalon)>(
        load: _load,
        changes: beauty.changes,
        builder: (context, data, _) => _body(BeautyStrings.of(context), data.$1, data.$2),
      ),
    );
  }

  Widget _body(BeautyStrings s, ProSchedule own, ProSalon salon) {
    final hours = own.days.isNotEmpty
        ? own.days
        : [for (final d in salon.hours) ProInterval(d.weekday, d.start, d.end)];
    final now = CityTime.now();
    final ahead = own.timeOff.where((t) => t.end.isAfter(now)).toList();
    return BeautyList(
      children: [
        if (hours.isEmpty) V2Empty(s['scheduleEmpty']),
        if (hours.isNotEmpty)
          for (var day = 1; day <= 7; day++) _row(s, hours, own.breaks, day),
        if (ahead.isNotEmpty) V2Section(s['timeOff']),
        for (final t in ahead)
          V2Item(
            key: Key('time-off-${t.id}'),
            icon: Icons.event_busy_outlined,
            title:
                '${formatDayLong(s.lang, t.start)} ${clock(t.start)} – ${formatDayLong(s.lang, t.end)} ${clock(t.end)}',
            subtitle: t.reason,
          ),
        if (salon.address != null) V2Item(icon: Icons.place_outlined, title: salon.address!),
        V2Note(s[own.days.isNotEmpty ? 'scheduleOwnNote' : 'scheduleNote']),
      ],
    );
  }

  Widget _row(BeautyStrings s, List<ProInterval> hours, List<ProInterval> breaks, int day) {
    final open = hours.where((h) => h.weekday == day);
    final pauses = breaks.where((h) => h.weekday == day).map((h) => '${h.start}–${h.end}').join(', ');
    final text = open.isEmpty ? s['dayOff'] : open.map((h) => '${h.start}–${h.end}').join(', ');
    return V2Item(
      key: Key('hours-$day'),
      title: formatWeekdayName(s.lang, day),
      subtitle: pauses.isEmpty || open.isEmpty ? text : '$text · ${s['breakLabel']} $pauses',
    );
  }
}
