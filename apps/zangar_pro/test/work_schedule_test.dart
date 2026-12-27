import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/schedule_summary.dart';
import 'package:zangar_pro/ui/work_schedule_screen.dart';

import 'support/fake_jobs.dart' show FakeApi;

List<ProScheduleDay> _days(Iterable<int> wd, [String a = '09:00', String b = '18:00']) =>
    [for (final d in wd) ProScheduleDay(weekday: d, start: a, end: b)];

void main() {
  test('working days collapse into ranges', () {
    expect(workDaysLabel('ru', _days([1, 2, 3, 4, 5])), 'Пн – Пт');
    expect(workDaysLabel('ru', _days([1, 2, 4, 6, 7])), 'Пн, Вт, Чт, Сб, Вс');
    expect(workDaysLabel('en', _days([2, 3, 4, 6])), 'Tue – Thu, Sat');
  });

  test('distinct intervals keep weekday order', () {
    final d = [..._days([1, 2]), ..._days([3], '10:00', '16:00')];
    expect(workIntervals(d), ['09:00 – 18:00', '10:00 – 16:00']);
  });

  testWidgets('availability shows read-only company days and intervals', (t) async {
    final api = FakeApi([])..scheduleData.addAll(_days([1, 2, 3, 4, 5]));
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        home: AvailabilityScreen(api: api, initialAvailable: true),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('work-day-chips')), findsOneWidget);
    expect(find.byKey(const Key('work-intervals')), findsOneWidget);
    expect(find.text('09:00 – 18:00'), findsOneWidget);
  });

  testWidgets('availability hides the blocks when the company schedule is empty', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        home: AvailabilityScreen(api: FakeApi([]), initialAvailable: true),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('work-day-chips')), findsNothing);
  });

  testWidgets('work schedule screen shows hours, after-hours block and tabs', (t) async {
    final days = _days([1, 2, 3, 4, 5, 6, 7]);
    final api = FakeApi([])..scheduleData.addAll(days);
    String? mode = 'unset';
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => mode = await openWorkScheduleScreen(
              c,
              api: api,
              me: api.meData,
              days: days,
              onMeChanged: (_) {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('work-block-hours')), findsOneWidget);
    expect(find.text('18:00 – 24:00'), findsOneWidget);
    await t.tap(find.byKey(const Key('schedule-mode-availability')));
    await t.pumpAndSettle();
    expect(find.text('Manage availability'), findsOneWidget);
    await t.tap(find.byKey(const Key('availability-back')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('schedule-mode-calendar')));
    await t.pumpAndSettle();
    expect(mode, 'month');
  });

  testWidgets('work schedule screen is honest when the schedule did not load', (t) async {
    final api = FakeApi([]);
    await t.pumpWidget(
      MaterialApp(
        home: WorkScheduleScreen(api: api, me: api.meData, days: null, onMeChanged: (_) {}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('work-schedule-empty')), findsOneWidget);
    expect(find.byKey(const Key('work-block-hours')), findsNothing);
  });
}
