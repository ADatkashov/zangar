import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/strings.dart';
import 'package:zangar_pro/ui/time_off_add_screen.dart';
import 'package:zangar_pro/ui/time_off_screen.dart';
import 'package:zangar_pro/ui/time_off_widgets.dart';

import 'support/fake_jobs.dart';

HttpJobsApi _http(List<http.Request> seen, int status, Object? body) => HttpJobsApi(
  baseUrl: 'https://hs.test',
  send: (build) async {
    final request = build() as http.Request;
    seen.add(request);
    return http.Response.bytes(body == null ? const [] : utf8.encode(jsonEncode(body)), status);
  },
);

Matcher _refused(int status, String code) =>
    throwsA(isA<JobsApiException>().having((e) => e.status, 'status', status).having((e) => e.code, 'code', code));

Future<void> _open(WidgetTester t, Widget screen, {String lang = 'ru', double textScale = 1, Size? size}) async {
  // a phone tall enough for the calendar and what follows it, unless a test asks for another
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size ?? const Size(390, 1000);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: zangarV31Theme(ZV31Family.work, Brightness.light),
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
      home: screen,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

final _month = DateTime(CityTime.now().year, CityTime.now().month);

ProTimeOff _period([String id = 'p1', int from = 11, int to = 13]) => ProTimeOff(
  id: id,
  startsOn: DateTime(_month.year, _month.month, from),
  endsOn: DateTime(_month.year, _month.month, to),
);

String _iso(int day) => DateTime(_month.year, _month.month, day).toIso8601String().substring(0, 10);

void main() {
  group('API client', () {
    test('lists periods with their dates', () async {
      final seen = <http.Request>[];
      final got = await _http(seen, 200, [
        {'id': 'a', 'startsOn': '2027-01-30', 'endsOn': '2027-02-02'},
      ]).timeOff();
      expect(seen.single.method, 'GET');
      expect(seen.single.url.path, '/api/v1/pro/time-off');
      expect(got.single.startsOn, DateTime(2027, 1, 30));
      expect(got.single.endsOn, DateTime(2027, 2, 2));
      expect(got.single.days, 4);
    });

    test('adds whole days as YYYY-MM-DD and nothing else', () async {
      final seen = <http.Request>[];
      await _http(seen, 201, {
        'id': 'a',
        'startsOn': '2027-01-05',
        'endsOn': '2027-01-09',
      }).addTimeOff(DateTime(2027, 1, 5), DateTime(2027, 1, 9));
      expect(seen.single.method, 'POST');
      expect(jsonDecode(seen.single.body), {'startsOn': '2027-01-05', 'endsOn': '2027-01-09'});
    });

    test('removes by id', () async {
      final seen = <http.Request>[];
      await _http(seen, 204, null).removeTimeOff('a');
      expect(seen.single.method, 'DELETE');
      expect(seen.single.url.path, '/api/v1/pro/time-off/a');
    });

    test('keeps the server error codes', () async {
      final day = DateTime(2027, 1, 5);
      await expectLater(
        _http([], 422, {'code': 'invalid_time_off'}).addTimeOff(day, day),
        _refused(422, 'invalid_time_off'),
      );
      await expectLater(
        _http([], 409, {'code': 'too_many_periods'}).addTimeOff(day, day),
        _refused(409, 'too_many_periods'),
      );
      await expectLater(
        _http([], 404, {'code': 'time_off_not_found'}).removeTimeOff('a'),
        _refused(404, 'time_off_not_found'),
      );
    });
  });

  test('period labels in RU, KK and EN, across months and years', () {
    final today = DateTime(2027, 1, 1);
    String f(String lang, DateTime a, DateTime b) => formatTimeOffPeriod(lang, a, b, today);
    expect(f('ru', DateTime(2027, 1, 11), DateTime(2027, 1, 13)), '11–13 января');
    expect(f('kk', DateTime(2027, 1, 11), DateTime(2027, 1, 13)), '11–13 қаңтар');
    expect(f('en', DateTime(2027, 1, 11), DateTime(2027, 1, 11)), '11 January');
    expect(f('ru', DateTime(2027, 1, 30), DateTime(2027, 2, 2)), '30 января – 2 февраля');
    expect(f('en', DateTime(2027, 12, 30), DateTime(2028, 1, 2)), '30 December – 2 January 2028');
  });

  test('RU, KK and EN carry the same days-off texts', () {
    Set<String> keys(String l) => Strings.table(l).keys.where((k) => k.startsWith('timeOff')).toSet();
    expect(keys('ru'), isNotEmpty);
    expect(keys('kk'), keys('ru'));
    expect(keys('en'), keys('ru'));
  });

  testWidgets('the schedule day leads to the days off', (t) async {
    final api = FakeApi([])..timeOffData.add(_period());
    await _open(t, Scaffold(body: ScheduleScreen(api: api)));
    expect(find.text('Отпуск, праздник, больничный'), findsOneWidget);
    await _tap(t, 'open-time-off');
    expect(find.byType(TimeOffScreen), findsOneWidget);
    expect(find.text('3 дня'), findsOneWidget);
    expect(find.textContaining('11–13 '), findsOneWidget);
  });

  testWidgets('deleting asks first; cancel keeps the period', (t) async {
    final api = FakeApi([])..timeOffData.add(_period());
    await _open(t, TimeOffScreen(api: api));
    await _tap(t, 'time-off-p1');
    expect(find.text('Удалить период?'), findsOneWidget);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);

    await _tap(t, 'time-off-p1');
    await t.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await t.pumpAndSettle();
    expect(api.calls, ['time-off-remove:p1']);
    expect(find.text('Выходных дней нет'), findsOneWidget);
    expect(find.byKey(const Key('time-off-add')), findsOneWidget);
  });

  testWidgets('a period removed elsewhere says so and disappears', (t) async {
    final api = FakeApi([])..timeOffData.add(_period());
    await _open(t, TimeOffScreen(api: api));
    api
      ..timeOffData.clear()
      ..removeTimeOffError = const JobsApiException(404, 'time_off_not_found');
    await _tap(t, 'time-off-p1');
    await t.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await t.pumpAndSettle();
    expect(find.text('Этот период уже удалён.'), findsOneWidget);
    expect(find.byKey(const Key('time-off-p1')), findsNothing);
    expect(find.byKey(const Key('time-off-add')), findsOneWidget);
  });

  testWidgets('a failed delete keeps the period and says so', (t) async {
    final api = FakeApi([])
      ..timeOffData.add(_period())
      ..removeTimeOffError = const JobsApiException(0, 'offline');
    await _open(t, TimeOffScreen(api: api));
    await _tap(t, 'time-off-p1');
    await t.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('time-off-p1')), findsOneWidget);
    expect(find.text('Не получилось. Проверьте соединение и попробуйте ещё раз.'), findsOneWidget);
  });

  testWidgets('a failed load offers a retry', (t) async {
    final api = FakeApi([])..timeOffError = const JobsApiException(500, 'internal_error');
    await _open(t, TimeOffScreen(api: api));
    expect(find.byKey(const Key('time-off-error')), findsOneWidget);
    api.timeOffError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('time-off-empty')), findsOneWidget);
  });

  testWidgets('add: nothing to save before a day is picked, then the chosen range is sent', (t) async {
    final api = FakeApi([]);
    await _open(t, TimeOffScreen(api: api));
    await _tap(t, 'time-off-add');
    expect(
      t
          .widget<FilledButton>(
            find.descendant(of: find.byKey(const Key('time-off-save')), matching: find.byType(FilledButton)),
          )
          .onPressed,
      isNull,
    );
    await _tap(t, 'time-off-day-11-${_month.month}');
    await _tap(t, 'time-off-day-13-${_month.month}');
    await _tap(t, 'time-off-save');
    expect(api.calls, ['time-off-add:${_iso(11)}:${_iso(13)}']);
    expect(find.byType(TimeOffAddScreen), findsNothing);
    expect(find.text('3 дня'), findsOneWidget);
  });

  testWidgets('one tap is a one-day period and the arrows change the month', (t) async {
    final api = FakeApi([]);
    await _open(t, TimeOffAddScreen(api: api));
    await _tap(t, 'time-off-next');
    final next = DateTime(_month.year, _month.month + 1, 5);
    await _tap(t, 'time-off-day-5-${next.month}');
    await _tap(t, 'time-off-save');
    final iso = next.toIso8601String().substring(0, 10);
    expect(api.calls, ['time-off-add:$iso:$iso']);
  });

  testWidgets('invalid range: the server refusal is explained and the dates are picked again', (t) async {
    final api = FakeApi([])..addTimeOffError = const JobsApiException(422, 'invalid_time_off');
    await _open(t, TimeOffAddScreen(api: api));
    await _tap(t, 'time-off-day-13-${_month.month}');
    await _tap(t, 'time-off-day-11-${_month.month}');
    await _tap(t, 'time-off-save');
    expect(api.calls, ['time-off-add:${_iso(13)}:${_iso(11)}']);
    expect(find.textContaining('Проверьте даты'), findsOneWidget);
    expect(find.byKey(const Key('time-off-save')), findsNothing);
    await _tap(t, 'time-off-change');
    expect(find.textContaining('Проверьте даты'), findsNothing);
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('limit reached: only the way back to the list is offered', (t) async {
    final api = FakeApi([])..addTimeOffError = const JobsApiException(409, 'too_many_periods');
    await _open(t, TimeOffScreen(api: api));
    await _tap(t, 'time-off-add');
    await _tap(t, 'time-off-day-11-${_month.month}');
    await _tap(t, 'time-off-save');
    expect(find.textContaining('не более 50'), findsOneWidget);
    expect(find.byKey(const Key('time-off-save')), findsNothing);
    await _tap(t, 'time-off-back');
    expect(find.byType(TimeOffAddScreen), findsNothing);
  });

  testWidgets('a lost connection on save keeps the choice and allows another try', (t) async {
    final api = FakeApi([])..addTimeOffError = const JobsApiException(0, 'offline');
    await _open(t, TimeOffAddScreen(api: api));
    await _tap(t, 'time-off-day-11-${_month.month}');
    await _tap(t, 'time-off-save');
    expect(find.byKey(const Key('time-off-message')), findsOneWidget);
    api.addTimeOffError = null;
    await _tap(t, 'time-off-save');
    expect(api.calls.length, 2);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang: 320 px at 200 % text does not overflow', (t) async {
      final api = FakeApi([])
        ..timeOffData.add(_period())
        ..addTimeOffError = const JobsApiException(422, 'invalid_time_off');
      await _open(
        t,
        TimeOffScreen(api: api),
        lang: lang,
        textScale: 2,
        size: const Size(320, 640),
      );
      await t.scrollUntilVisible(find.byKey(const Key('time-off-add')), 200);
      await _tap(t, 'time-off-add');
      await t.scrollUntilVisible(find.byKey(Key('time-off-day-11-${_month.month}')), 200);
      await _tap(t, 'time-off-day-11-${_month.month}');
      await t.scrollUntilVisible(find.byKey(const Key('time-off-save')), 200);
      await _tap(t, 'time-off-save');
      expect(t.takeException(), isNull);
    });
  }
}
