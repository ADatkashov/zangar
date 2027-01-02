import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart' show ControlApiException;
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(WidgetTester t, FakeOrders api, {Size size = const Size(1600, 3200)}) async {
  t.view.physicalSize = size;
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

class _NoPayments extends FakeOrders {
  @override
  Future<List<ControlPayment>> payments() async => throw ControlApiException(503, 'test');
}

class _RefreshOrders extends FakeOrders {
  int? failure;

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async {
    final code = failure;
    if (code != null) throw ControlApiException(code, 'test');
    return super.list(status: status, specialistId: specialistId);
  }
}

void main() {
  testWidgets('a failed secondary dataset is said on screen, not shown as a silent zero', (t) async {
    await _pump(t, _NoPayments());
    expect(
      find.descendant(of: find.byKey(const Key('ana-incomplete')), matching: find.textContaining('платежи.')),
      findsOneWidget,
    );
  });

  testWidgets('phone: the overview chip alone and four figures (9615:422217)', (t) async {
    await _pump(t, FakeOrders(), size: const Size(780, 1688));
    for (final key in ['orders', 'done', 'average', 'cancelled']) {
      expect(find.byKey(Key('kpi-ana-$key')), findsOneWidget);
    }
    expect(find.byKey(const Key('ana-tab-overview')), findsOneWidget);
    for (final key in ['ana-tab-clients', 'ana-period-30', 'ana-dynamics']) {
      expect(find.byKey(Key(key)), findsNothing);
    }
  });

  testWidgets('complete data shows no partial-data note', (t) async {
    await _pump(t, FakeOrders());
    expect(find.byKey(const Key('ana-incomplete')), findsNothing);
  });

  for (final status in [401, 403, 503]) {
    testWidgets('analytics refresh with HTTP $status respects access', (t) async {
      final api = _RefreshOrders();
      await _pump(t, api);
      final kpi = find.byKey(const Key('kpi-ana-orders'));
      expect(kpi, findsOneWidget);
      api.failure = status;
      await t.drag(find.byKey(const Key('ana-scroll')), const Offset(0, 400));
      await t.pumpAndSettle();
      expect(kpi, status == 503 ? findsOneWidget : findsNothing);
      if (status == 403) {
        expect(find.byKey(const Key('forbidden')), findsOneWidget);
      }
    });
  }


  testWidgets('analytics: period, figures, dynamics, categories and companies over the loaded samples', (t) async {
    final api = FakeOrders()..extra.add(FakeOrders.orderWithPoint);
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-ana-orders')), findsOneWidget);
    expect(find.byKey(const Key('ana-dynamics')), findsOneWidget);
    expect(find.byKey(const Key('ana-by-status')), findsNothing);
    expect(find.byKey(const Key('ana-refresh')), findsNothing);
    expect(find.byKey(const Key('ana-by-categories')), findsOneWidget);
    expect(find.byKey(const Key('ana-top-partners')), findsOneWidget);
    expect(find.byKey(const Key('ana-period-30')), findsOneWidget);
    // o1 has no category on the fake; o2 is c1 (Электрика).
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
