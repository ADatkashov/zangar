import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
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
    home: AnalyticsScreen(api: api, catalog: FakeCatalog(), partners: FakePartners()),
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

    // Clients tab (090): sample counts + top clients from the clients list.
    await t.tap(find.byKey(const Key('ana-tab-clients')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-top-clients')), findsOneWidget);
    expect(find.text('Айдана'), findsOneWidget);

    // Business tab (091): partners list aggregates.
    await t.tap(find.byKey(const Key('ana-tab-business')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-by-city-partners')), findsOneWidget);

    // Specialists tab (092): global specialists aggregates.
    await t.ensureVisible(find.byKey(const Key('ana-tab-specialists')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-tab-specialists')));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('ana-tab-scroll-3')), const Offset(0, -320));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-by-company')), findsOneWidget);

    // Services tab (093): catalog aggregates.
    await t.ensureVisible(find.byKey(const Key('ana-tab-services')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-tab-services')));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('ana-tab-scroll-4')), const Offset(0, -320));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-svc-by-category')), findsOneWidget);

    // Finance tab (094): payments/payouts aggregates.
    await t.ensureVisible(find.byKey(const Key('ana-tab-finance')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-tab-finance')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-by-pay-status')), findsOneWidget);
    expect(find.byKey(const Key('kpi-ana-fin-paid')), findsOneWidget);
  });
}
