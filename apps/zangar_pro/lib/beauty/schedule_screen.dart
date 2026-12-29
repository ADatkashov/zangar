import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../ui/schedule_format.dart' show formatWeekdayName;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// The salon's weekly hours, read only: the only schedule the API has. Breaks, time off and a day-off request are
/// not in it, so they are not shown.
class BeautyScheduleScreen extends StatelessWidget {
  const BeautyScheduleScreen({super.key, required this.beauty, required this.partnerId});
  final BeautyWorkspace beauty;
  final String partnerId;

  @override
  Widget build(BuildContext context) {
    return BeautyPage(
      title: BeautyStrings.of(context)['mySchedule'],
      body: BeautyLoad<ProSalon>(
        load: () => beauty.api.salon(partnerId),
        changes: beauty.changes,
        builder: (context, salon, _) {
          final s = BeautyStrings.of(context);
          return BeautyList(
            children: [
              if (salon.hours.isEmpty) BeautyEmpty(s['scheduleEmpty']),
              if (salon.hours.isNotEmpty)
                for (var day = 1; day <= 7; day++) _row(s, salon.hours, day),
              if (salon.address != null) BeautyItem(icon: Icons.place_outlined, title: salon.address!),
              BeautyNote(s['scheduleNote']),
            ],
          );
        },
      ),
    );
  }

  Widget _row(BeautyStrings s, List<WorkingDay> hours, int day) {
    final open = hours.where((h) => h.weekday == day);
    return BeautyItem(
      key: Key('hours-$day'),
      title: formatWeekdayName(s.lang, day),
      subtitle: open.isEmpty ? s['dayOff'] : open.map((h) => '${h.start}–${h.end}').join(', '),
    );
  }
}
