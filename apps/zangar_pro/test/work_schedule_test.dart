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

  testWidgets('availability sheet states its scope and leaves the company hours to their screen', (t) async {
    final api = FakeApi([])..scheduleData.addAll(_days([1, 2, 3, 4, 5]));
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AvailabilityScreen(api: api, initialAvailable: true),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Влияет на новые назначения в рамках графика компании.'), findsOneWidget);
    expect(find.text('Уже принятые заказы остаются за вами.'), findsOneWidget);
    expect(find.textContaining('09:00'), findsNothing);
    expect(api.calls, isEmpty);
  });

  testWidgets('a failed save stays in the sheet, says so and keeps the choice', (t) async {
    final api = _RefusingApi();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AvailabilityScreen(api: api, initialAvailable: true))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('availability-screen-switch')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('availability-save')));
    await t.pumpAndSettle();
    expect(find.text('Could not save'), findsOneWidget);
    expect(t.widget<Switch>(find.byKey(const Key('availability-screen-switch'))).value, isFalse);
  });

  testWidgets('work schedule screen lists every weekday read-only', (t) async {
    final days = [..._days([1, 2, 3, 4]), ..._days([6], '10:00', '16:00')];
    final api = FakeApi([])..scheduleData.addAll(days);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => openWorkScheduleScreen(c, api: api, me: api.meData, days: days, onMeChanged: (_) {}),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('09:00–18:00'), findsNWidgets(4));
    expect(find.text('10:00–16:00'), findsOneWidget);
    expect(find.text('Closed'), findsNWidgets(2));
    expect(find.byKey(const Key('work-schedule-note')), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.byType(WorkScheduleScreen), findsNothing);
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
    expect(find.text('Monday'), findsNothing);
  });
}

class _RefusingApi extends FakeApi {
  _RefusingApi() : super([]);

  @override
  Future<ProMe> setAvailability(bool available) async => throw const JobsApiException(502, 'http_502');
}
