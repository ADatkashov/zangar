import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(360 * 3, 780 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('en')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Finance compact: no duplicate title, 2-line subtitle, KPI grid, tab hint',
    (t) async {
      await _pump(t, FinanceScreen(api: FakeOrders()));
      expect(find.text('Finance'), findsNothing);
      final sub = t.widget<Text>(find.byKey(const Key('section-subtitle')));
      expect(sub.maxLines, 2);
      final a = t.getTopLeft(find.byKey(const Key('kpi-fin-total')));
      final b = t.getTopLeft(find.byKey(const Key('kpi-fin-sum')));
      final c = t.getTopLeft(find.byKey(const Key('kpi-fin-refunds')));
      expect(a.dy, b.dy);
      expect(b.dx, greaterThan(a.dx));
      expect(c.dy, greaterThan(a.dy));
      expect(
        t.getTopRight(find.byKey(const Key('kpi-fin-sum'))).dx,
        lessThanOrEqualTo(360),
      );
      expect(find.byKey(const Key('fin-tab-payouts')), findsOneWidget);
    },
  );

  testWidgets(
    'Analytics compact: no duplicate title, KPI cards all on screen',
    (t) async {
      await _pump(
        t,
        AnalyticsScreen(
          api: FakeOrders(),
          catalog: FakeCatalog(),
          partners: FakePartners(),
        ),
      );
      expect(find.text('Analytics'), findsNothing);
      expect(
        t.getTopRight(find.byKey(const Key('kpi-ana-done'))).dx,
        lessThanOrEqualTo(360),
      );
      // One chip, as frame 9615:422217 draws it.
      expect(find.byKey(const Key('tabs-more-hint')), findsNothing);
    },
  );
}
