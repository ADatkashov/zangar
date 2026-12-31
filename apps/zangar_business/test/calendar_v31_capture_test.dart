import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/ui/calendar_screen.dart';
import 'package:zangar_business/ui/schedule_screen.dart';
import 'package:zangar_business/ui/specialist_schedule_screen.dart';

import 'calendar_fixtures.dart';
import 'support/shot.dart';

const _phone = Size(390, 844);

void main() {
  final day = DateTime(2026, 12, 30);
  Future<void> shot(WidgetTester t, String name, [List<String> taps = const []]) => captureScreen(
    t,
    name,
    CalendarScreen(api: calendarDayFixture(day), initialDay: day),
    logical: _phone,
    settle: (t) async {
      await t.pumpAndSettle();
      for (final key in taps) {
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }
    },
  );
  testWidgets('capture 060 day', skip: !shotsEnabled, (t) => shot(t, '060'));
  testWidgets('capture 063 week', skip: !shotsEnabled, (t) => shot(t, '063', ['calendar-mode-week']));
  testWidgets('capture 064 month', skip: !shotsEnabled, (t) => shot(t, '064', ['calendar-mode-month']));
  testWidgets('capture 065 sheet', skip: !shotsEnabled, (t) => shot(t, '065', ['calendar-block-o2']));
  testWidgets('capture 065 sheet with reschedule', skip: !shotsEnabled, (t) => shot(t, '065-reschedule', ['calendar-block-o1']));
  testWidgets('capture 068 assign', skip: !shotsEnabled, (t) => shot(t, '068', ['calendar-block-o4']));
  testWidgets('capture 069 selected', skip: !shotsEnabled, (t) => shot(t, '069', ['calendar-row-sp1']));
  testWidgets('capture 060 dark', skip: !shotsEnabled, (t) => captureScreen(t, '060-dark', CalendarScreen(api: calendarDayFixture(day), initialDay: day), logical: _phone, mode: ThemeMode.dark));
  testWidgets('capture hours before', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'before-066', ScheduleScreen(api: calendarDayFixture(DateTime(2026, 12, 30))), logical: _phone);
  });
  testWidgets('capture specialist hours before', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'before-067', SpecialistScheduleScreen(api: calendarDayFixture(DateTime(2026, 12, 30)), specialist: calendarTeam.first), logical: _phone);
  });
}
