import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/team_stats.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/team_stats_screen.dart';

import 'ui_test.dart' show FakeApi;

Future<void> openStats(WidgetTester t, FakeApi api, {String lang = 'ru', double scale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(scale > 1 ? 320 : 400, 800);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: scale > 1 ? businessDarkTheme() : businessLightTheme(),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: TeamStatsScreen(api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('week by default, period requests and employee navigation', (t) async {
    final api = FakeApi([]);
    await openStats(t, api);
    expect(find.byKey(const Key('team-chart')), findsOneWidget);
    expect(find.byKey(const Key('team-workload')), findsOneWidget);
    for (final period in [TeamPeriod.week, TeamPeriod.today, TeamPeriod.month]) {
      if (period != TeamPeriod.week) {
        await t.tap(find.byKey(Key('team-period-${period.name}')));
        await t.pumpAndSettle();
      }
      final range = TeamRange.preset(period, businessToday(DateTime.now()));
      expect(api.calls, contains('teamStats:${dateKey(range.from)}:${dateKey(range.to)}'));
    }
    await t.tap(find.byKey(const Key('team-period-custom')));
    await t.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    final employee = find.byKey(const Key('team-efficiency-sp1'));
    await t.ensureVisible(employee);
    await t.tap(employee);
    await t.pumpAndSettle();
    expect(find.byType(EmployeeScreen), findsOneWidget);
  });

  testWidgets('offline aggregate can recover without stale totals', (t) async {
    final api = FakeApi([])..teamStatsError = TimeoutException('offline');
    await openStats(t, api);
    expect(find.byKey(const Key('team-stats-offline')), findsOneWidget);
    api.teamStatsError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('team-chart')), findsOneWidget);
  });

  for (final language in ['ru', 'kk', 'en']) {
    testWidgets('320dp dark 200% $language', (t) async {
      await openStats(t, FakeApi([]), lang: language, scale: 2);
      await t.ensureVisible(find.byKey(const Key('team-workload')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
