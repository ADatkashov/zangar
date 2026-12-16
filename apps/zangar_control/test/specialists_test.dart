import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/specialists_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, FakePartners api) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: SpecialistsScreen(api: api, orders: FakeOrders()..extra.add(FakeOrders.orderWithPoint)),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('global list: KPI, search, linked filter, dialog verify/link actions', (t) async {
    final api = FakePartners();
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-sp-total')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsOneWidget);

    await t.tap(find.byKey(const Key('sp-filter-linked')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsNothing);

    await t.tap(find.byKey(const Key('sp-filter-all')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sp-search')), 'айдос');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
    expect(find.byKey(const Key('specialist-sp2')), findsNothing);

    await t.enterText(find.byKey(const Key('sp-search')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp2')));
    await t.pumpAndSettle();
    expect(find.text('Специалист'), findsOneWidget);
    expect(find.byKey(const Key('sp-history-order-o2')), findsOneWidget);
    expect(find.byKey(const Key('sp-schedule-day-1')), findsOneWidget);
    expect(find.textContaining('09:00–18:00'), findsOneWidget);

    // Verify documents via the existing control endpoint.
    await t.tap(find.byKey(const Key('sp-verify-sp2')));
    await t.pumpAndSettle();
    expect(api.verificationCalls, ['sp2:true']);

    // Link a Pro account by Keycloak subject.
    await t.drag(find.byKey(const Key('sp-schedule-day-1')), const Offset(0, -320));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sp-link-subject')), 'pro-subject-1');
    t.widget<FilledButton>(find.byKey(const Key('sp-link-btn'))).onPressed!();
    await t.pumpAndSettle();
    expect(api.calls, ['link:p1:sp2:pro-subject-1']);
  });

  testWidgets('empty global list shows the empty state', (t) async {
    final api = FakePartners()..globalItems = [];
    await _pump(t, api);
    expect(find.byKey(const Key('sp-empty')), findsOneWidget);
  });
}
