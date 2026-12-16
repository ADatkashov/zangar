import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, FakeOrders api) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: AnalyticsScreen(api: api, catalog: FakeCatalog()),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('analytics: KPI/dynamics/status/cities/partners over the loaded samples', (t) async {
    final api = FakeOrders()..extra.add(FakeOrders.orderWithPoint);
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-ana-orders')), findsOneWidget);
    expect(find.byKey(const Key('ana-dynamics')), findsOneWidget);
    expect(find.byKey(const Key('ana-by-status')), findsOneWidget);
    expect(find.byKey(const Key('ana-by-cities')), findsOneWidget);
    expect(find.byKey(const Key('ana-by-categories')), findsOneWidget);
    expect(find.byKey(const Key('ana-top-partners')), findsOneWidget);
    expect(find.byKey(const Key('ana-note')), findsOneWidget);
    // o1 has no city/category on the fake; o2 is almaty/c1 (Электрика).
    expect(find.textContaining('Алматы'), findsWidgets);
    expect(find.textContaining('Электрика'), findsWidgets);
    expect(find.textContaining('Мастер ТОО'), findsWidgets);
  });
}
