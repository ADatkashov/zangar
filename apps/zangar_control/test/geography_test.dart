import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart' show CityAdminRow;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/ui/geography_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;

Future<void> _pump(WidgetTester t, FakeCatalog api) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: GeographyScreen(api: api),
  ));
  await t.pumpAndSettle();
}

class _FailingCities extends FakeCatalog {
  int status = 500;

  @override
  Future<List<CityAdminRow>> adminCities() async =>
      throw ControlApiException(status, 'failure', 'trace-403');
}

void main() {
  testWidgets('only the status determines access denial, even with 403 in trace id', (t) async {
    final api = _FailingCities();
    await _pump(t, api);
    expect(find.byKey(const Key('geo-error')), findsOneWidget);
    api.status = 403;
    await t.tap(find.byKey(const Key('geo-refresh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
  });


  testWidgets('cities list: KPI, search, edit sheet with geo box', (t) async {
    final api = FakeCatalog();
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-geo-total')), findsOneWidget);
    expect(find.byKey(const Key('geo-city-almaty')), findsOneWidget);
    expect(find.byKey(const Key('geo-city-astana')), findsOneWidget);

    await t.enterText(find.byKey(const Key('geo-search')), 'астана');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('geo-city-astana')), findsOneWidget);
    expect(find.byKey(const Key('geo-city-almaty')), findsNothing);

    await t.enterText(find.byKey(const Key('geo-search')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('geo-city-almaty')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('geo-city-box')), findsOneWidget);
    expect(find.textContaining('43.1200'), findsWidgets);

    for (final invalid in ['NaN', 'Infinity', '91', 'abc']) {
      await t.enterText(find.byKey(const Key('geo-f-south')), invalid);
      await t.pump();
      expect(find.byKey(const Key('geo-invalid')), findsOneWidget);
      expect(t.widget<FilledButton>(find.byKey(const Key('geo-save'))).onPressed, isNull);
    }
    await t.enterText(find.byKey(const Key('geo-f-south')), '43,12');
    // Edit sheet (098): rename and save through the admin endpoint.
    await t.enterText(find.byKey(const Key('geo-f-name-ru')), 'Алматы (центр)');
    await t.ensureVisible(find.byKey(const Key('geo-save')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('geo-save'))).onPressed, isNotNull);
    t.widget<FilledButton>(find.byKey(const Key('geo-save'))).onPressed!();
    await t.pumpAndSettle();
    expect(api.savedCities.length, 1);
    expect(api.savedCities.single.nameRu, 'Алматы (центр)');
    expect(api.savedCities.single.south, 43.12);
  });
}
