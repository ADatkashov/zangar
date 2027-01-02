import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:zangar_control/shell/overview_screen.dart';
import 'package:zangar_control/shell/overview_today_data.dart';
import 'package:zangar_control/ui/localization/today_loc.dart';
import 'package:zangar_control/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

ApplicationsApi _applications(int status, List<Map<String, Object>> rows) =>
    ApplicationsApi(
      baseUrl: 'http://x',
      send: (request) async => http.Response(
        jsonEncode(status == 200 ? rows : {'code': 'forbidden'}),
        status,
      ),
    );

Future<void> _pump(WidgetTester t, ApplicationsApi applications) async {
  await t.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: OverviewScreen(
          disputes: FakeApi([dispute()]),
          support: FakeSupport(),
          applications: applications,
          onCompanies: () {},
          onDisputes: () {},
          onSupport: () {},
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('a full page is a lower bound without an oldest record', () {
    final full = QueueFacts.of([DateTime(2026), DateTime(2025)], 2);
    expect((full.label, full.since), ('≥2', null));
    final part = QueueFacts.of([DateTime(2026), DateTime(2025)], 3);
    expect((part.label, part.since), ('2', DateTime(2025)));
  });

  test('ages and Russian plurals', () {
    final s = Strings('ru');
    expect(todayAge(s, const Duration(hours: 28)), '1 дн 4 ч');
    expect(todayAge(s, const Duration(minutes: 12)), '12 мин');
    expect(
      [
        for (final n in [1, 2, 5, 11, 21]) todayTickets(s, n),
      ],
      [
        '1 обращение',
        '2 обращения',
        '5 обращений',
        '11 обращений',
        '21 обращение',
      ],
    );
  });

  testWidgets(
    'a queue row counts only waiting applications; unread figures stay dashes',
    (t) async {
      await _pump(
        t,
        _applications(200, [
          {'status': 'SUBMITTED'},
          {'status': 'UNDER_REVIEW'},
          {'status': 'APPROVED'},
        ]),
      );
      final row = find.byKey(const Key('today-queue-companies'));
      expect(
        find.descendant(of: row, matching: find.text('2')),
        findsOneWidget,
      );
      // No paged order list is wired, so today's figures are not known.
      final done = find.byKey(const Key('today-kpi-done'));
      expect(
        find.descendant(of: done, matching: find.text('—')),
        findsOneWidget,
      );
    },
  );

  testWidgets('a queue the operator may not read is not offered', (t) async {
    await _pump(t, _applications(403, const []));
    expect(find.byKey(const Key('today-queue-companies')), findsNothing);
    expect(find.byKey(const Key('overview-disputes')), findsOneWidget);
  });
}
