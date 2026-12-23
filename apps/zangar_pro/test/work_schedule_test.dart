import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/schedule_summary.dart';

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
}
