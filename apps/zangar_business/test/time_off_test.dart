import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

const _person = Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true);

DaysOff _period() => DaysOff(id: 'a', startsOn: DateTime(2027, 1, 5), endsOn: DateTime(2027, 1, 9));

Future<void> _pump(WidgetTester t, OrdersApi api, {PartnerPermissions? permissions, String lang = 'ru', Size size = const Size(400, 1500), double textScale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(PartnerAccessScope(
    permissions: permissions ?? PartnerPermissions.open,
    child: MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: businessLightTheme(),
      home: EmployeeScreen(api: api, specialist: _person),
    ),
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Picks today as both ends in the range picker.
Future<void> _pickToday(WidgetTester t) async {
  await _tap(t, 'time-off-add');
  final day = find.text('${CityTime.now().day}');
  await t.tap(day.first);
  await t.pumpAndSettle();
  await t.tap(day.first);
  await t.pumpAndSettle();
  final dialog = t.element(find.byType(DateRangePickerDialog));
  await t.tap(find.text(MaterialLocalizations.of(dialog).saveButtonLabel));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('list, add and remove days off; the note says assigned orders stay', (t) async {
    final api = FakeApi([])..daysOff = [_period()];
    // Wider than a phone: the test font makes the framework picker's «Начальная дата» header far wider than Golos does.
    await _pump(t, api, size: const Size(700, 1500));
    expect(find.text('5 янв 2027 – 9 янв 2027'), findsOneWidget);
    expect(find.textContaining('Уже назначенные заказы остаются'), findsOneWidget);
    await _tap(t, 'time-off-remove-a');
    await _tap(t, 'time-off-remove-keep');
    expect(api.calls, isNot(contains('removeDaysOff:sp1:a')));
    await _tap(t, 'time-off-remove-a');
    await _tap(t, 'time-off-remove-confirm');
    expect(api.calls, contains('removeDaysOff:sp1:a'));
    expect(find.byKey(const Key('time-off-empty')), findsOneWidget);
    expect(find.text('Выходные убраны.'), findsOneWidget);

    await _pickToday(t);
    final n = CityTime.now();
    final iso = DateTime(n.year, n.month, n.day).toIso8601String().substring(0, 10);
    expect(api.calls, contains('addDaysOff:sp1:$iso:$iso'));
    expect(find.byKey(const Key('time-off-remove-off1')), findsOneWidget);
    expect(find.text('Выходные добавлены.'), findsOneWidget);
  });

  testWidgets('every server refusal has its own message', (t) async {
    final api = FakeApi([])..daysOff = [_period()];
    await _pump(t, api, size: const Size(700, 1500));
    for (final (status, code, text) in [
      (422, 'invalid_time_off', 'Проверьте даты'),
      (409, 'too_many_periods', 'Слишком много периодов'),
      (403, 'insufficient_role', 'Ваша роль не позволяет менять'),
      (404, 'specialist_not_found', 'Мастер не найден'),
      (500, 'http_500', 'Не удалось выполнить'),
    ]) {
      api.addDaysOffError = OrdersApiException(status, code);
      await _pickToday(t);
      expect(t.widget<Text>(find.byKey(const Key('time-off-message'))).data, contains(text), reason: code);
    }
    api.removeDaysOffError = const OrdersApiException(404, 'time_off_not_found');
    api.daysOff = [_period()];
    final loads = api.daysOffLoads;
    await _tap(t, 'time-off-remove-a');
    await _tap(t, 'time-off-remove-confirm');
    expect(find.text('Этот период уже убран.'), findsOneWidget);
    expect(api.daysOffLoads, loads + 1);
  });

  testWidgets('a role without the write permission only reads; without read there is no section', (t) async {
    final api = FakeApi([])..daysOff = [_period()];
    await _pump(t, api, permissions: const PartnerPermissions('VIEWER', {'SCHEDULE_READ'}));
    expect(find.text('5 янв 2027 – 9 янв 2027'), findsOneWidget);
    expect(find.byKey(const Key('time-off-add')), findsNothing);
    expect(find.byKey(const Key('time-off-remove-a')), findsNothing);

    final none = FakeApi([]);
    await t.pumpWidget(const SizedBox());
    await _pump(t, none, permissions: const PartnerPermissions('', {}));
    expect(find.byKey(const Key('time-off-section')), findsNothing);
    expect(none.daysOffLoads, 0);
  });

  testWidgets('a failed load offers a retry and no adding', (t) async {
    final api = FakeApi([])..daysOffError = const OrdersApiException(502, 'http_502');
    await _pump(t, api);
    expect(find.byKey(const Key('time-off-failed')), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.byKey(const Key('time-off-add'))).onPressed, isNull);
    api.daysOffError = null;
    await _tap(t, 'time-off-retry');
    expect(find.byKey(const Key('time-off-empty')), findsOneWidget);
  });

  for (final (lang, title) in [('ru', 'Выходные дни'), ('kk', 'Демалыс күндері'), ('en', 'Days off')]) {
    testWidgets('$lang: 320dp at 200% text without overflow', (t) async {
      await _pump(t, FakeApi([])..daysOff = [_period()], lang: lang, size: const Size(320, 568), textScale: 2);
      await t.scrollUntilVisible(find.byKey(const Key('time-off-add')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(title), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  test('the HTTP calls follow the contract', () async {
    final seen = <String>[];
    final api = HttpOrdersApi(
      baseUrl: 'https://x',
      send: (build) async {
        final r = build() as http.Request;
        seen.add('${r.method} ${r.url.path} ${r.body}');
        if (r.method == 'DELETE') return http.Response('', 204);
        const one = {'id': 'a', 'startsOn': '2027-01-05', 'endsOn': '2027-01-09'};
        return http.Response(jsonEncode(r.method == 'GET' ? [one] : one), r.method == 'GET' ? 200 : 201);
      },
    );
    final list = await api.daysOffOf('sp1');
    expect(list.single.endsOn, DateTime(2027, 1, 9));
    await api.addDaysOff('sp1', DateTime(2027, 1, 5), DateTime(2027, 1, 9));
    await api.removeDaysOff('sp1', 'a');
    expect(seen, [
      'GET /api/v1/partner/specialists/sp1/time-off ',
      'POST /api/v1/partner/specialists/sp1/time-off {"startsOn":"2027-01-05","endsOn":"2027-01-09"}',
      'DELETE /api/v1/partner/specialists/sp1/time-off/a ',
    ]);
  });

  testWidgets('capture days off', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'employee_days_off', EmployeeScreen(api: FakeApi([])..daysOff = [_period()], specialist: _person));
  });

  testWidgets('capture days off picker', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'employee_days_off_picker', EmployeeScreen(api: FakeApi([]), specialist: _person), logical: const Size(360, 780),
        settle: (t) async {
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('time-off-add')), 200, scrollable: find.byType(Scrollable).first);
      await _tap(t, 'time-off-add');
    });
  });
}
