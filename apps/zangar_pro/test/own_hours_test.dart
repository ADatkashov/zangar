import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;
import 'package:zangar_pro/app.dart' show proLightTheme;
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/strings.dart';

import 'support/fake_jobs.dart';

ProScheduleDay _day(int weekday, String start, String end) => ProScheduleDay(weekday: weekday, start: start, end: end);

void main() {
  List<String>? hours(List<ProScheduleDay>? days) =>
      days == null ? null : [for (final d in days) '${d.weekday} ${d.start}-${d.end}'];

  test('own weekly hours apply inside the company hours', () {
    final company = [_day(1, '09:00', '18:00'), _day(2, '09:00', '18:00')];
    expect(hours(workingDays(company, const [])), ['1 09:00-18:00', '2 09:00-18:00']);
    expect(hours(workingDays(const [], [_day(3, '10:00', '19:00')])), ['3 10:00-19:00']);
    expect(hours(workingDays(company, [_day(2, '10:00', '19:00'), _day(3, '10:00', '19:00')])), ['2 10:00-18:00']);
    expect(workingDays(null, const []), isNull);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('the day names the own hours when the company set none ($lang)', (t) async {
      final weekday = CityTime.now().weekday;
      final api = FakeApi([])..ownScheduleData.add(_day(weekday, '09:00', '19:00'));
      await t.pumpWidget(
        MaterialApp(
          theme: proLightTheme(),
          locale: Locale(lang),
          supportedLocales: [Locale(lang)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: ScheduleScreen(api: api)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('${Strings(lang)['workingTime']} 09:00–19:00'), findsOneWidget);
    });
  }
}
