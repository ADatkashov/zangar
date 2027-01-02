import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/schedule_format.dart' show formatWeekdayName;
import '../ui/schedule_widgets.dart' show ScheduleNotice;
import 'hours.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2_theme.dart';
import 'workspaces.dart';

/// «Мой график» (frame 127:204304), read only as the salon edits it: one line a weekday with its hours and break.
/// Time off shows on the weekday of its next seven days.
class BeautyScheduleScreen extends StatelessWidget {
  const BeautyScheduleScreen({super.key, required this.beauty, required this.partnerId});
  final BeautyWorkspace beauty;
  final String partnerId;

  @override
  Widget build(BuildContext context) => BeautyTheme(
    child: BeautyV31Theme(
      child: Builder(
        builder: (context) => Scaffold(
          body: Column(
            children: [
              ZV31AppBar.back(
                title: BeautyStrings.of(context)['mySchedule'],
                backLabel: MaterialLocalizations.of(context).backButtonTooltip,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: BeautyLoad<BeautyHours>(
                  load: () => BeautyHours.read(beauty.api, partnerId),
                  changes: beauty.changes,
                  builder: (context, hours, _) => _body(context, hours),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context, BeautyHours hours) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return BeautyList(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (hours.hours.isEmpty)
          Text(s['scheduleEmpty'], style: ZV31Text.body.copyWith(color: z.ink))
        else
          for (var day = 1; day <= 7; day++) ...[
            ZV31SummaryLine(
              key: Key('hours-$day'),
              label: formatWeekdayName(s.lang, day),
              value: _value(s, hours, day),
            ),
            const SizedBox(height: 4),
          ],
        const SizedBox(height: 4),
        ScheduleNotice(icon: Icons.apartment_outlined, text: s['scheduleManaged']),
      ],
    );
  }

  String _value(BeautyStrings s, BeautyHours hours, int weekday) {
    if (hours.dayOff(weekday)) return s['dayOff'];
    final now = CityTime.now();
    final away = hours.absence(DateTime(now.year, now.month, now.day + (weekday - now.weekday) % 7));
    if (away == '') return s['timeOff'];
    final pauses = hours.breaks.where((b) => b.weekday == weekday).map((b) => '${b.start}–${b.end}').join(', ');
    return [
      hours.open(weekday).map((h) => '${h.start}–${h.end}').join(', '),
      if (pauses.isNotEmpty) '${s['breakLabel']} $pauses',
      if (away != null) '${s['timeOff'].toLowerCase()} $away',
    ].join(' · ');
  }
}
