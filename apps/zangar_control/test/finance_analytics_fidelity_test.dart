import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_control/ui/finance_reports.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(
  WidgetTester t,
  Widget home, {
  Size size = const Size(800, 1600),
  double scale = 1,
  bool dark = false,
  String lang = 'ru',
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: dark ? zangarDarkTheme() : zangarLightTheme(),
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

class _FailingPayments extends FakeOrders {
  bool fail = true;
  @override
  Future<List<ControlPayment>> payments() async {
    if (fail) throw Exception('boom');
    return super.payments();
  }
}

Finder _kpi(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.textContaining(text));

void main() {
  test('financeDays groups the loaded payments by day, newest first, skipping undated rows', () {
    final days = financeDays([
      ControlPayment(
        intentId: 'a',
        orderId: 'o',
        status: 'succeeded',
        provider: 'm',
        amountTenge: 100,
        commissionTenge: 0,
        refundedTenge: 0,
        createdAt: DateTime(2026, 12, 8, 9),
      ),
      ControlPayment(
        intentId: 'b',
        orderId: 'o',
        status: 'partially_refunded',
        provider: 'm',
        amountTenge: 50,
        commissionTenge: 0,
        refundedTenge: 20,
        createdAt: DateTime(2026, 12, 8, 18),
      ),
      ControlPayment(
        intentId: 'c',
        orderId: 'o',
        status: 'failed',
        provider: 'm',
        amountTenge: 70,
        commissionTenge: 0,
        refundedTenge: 0,
        createdAt: DateTime(2026, 12, 9, 1),
      ),
      const ControlPayment(
        intentId: 'd',
        orderId: 'o',
        status: 'succeeded',
        provider: 'm',
        amountTenge: 999,
        commissionTenge: 0,
        refundedTenge: 0,
      ),
    ]);
    expect(days.map((d) => d.day.day), [9, 8]);
    expect(days[0].captured, 0);
    expect(days[1].count, 2);
    expect(days[1].captured, 150);
    expect(days[1].refunded, 20);
  });

  testWidgets('finance KPIs come from the listed payments and rows show the date', (t) async {
    await _pump(t, FinanceScreen(api: FakeOrders()));
    // 12 000 + 5 000 captured, 2 000 refunded; never the settled-only ledger value.
    expect(_kpi('kpi-fin-sum', '17\u00a0000\u00a0₸'), findsOneWidget);
    expect(_kpi('kpi-fin-refunds', '2\u00a0000\u00a0₸'), findsOneWidget);
    expect(find.byKey(const Key('payment-date-pay-1')), findsOneWidget);
    expect(find.textContaining('8 дек'), findsWidgets);
  });

  testWidgets('finance reports tab: ledger KPIs, daily breakdown, honest note', (t) async {
    await _pump(t, FinanceScreen(api: FakeOrders()));
    await t.ensureVisible(find.byKey(const Key('fin-tab-reports')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fin-tab-reports')));
    await t.pumpAndSettle();
    expect(_kpi('kpi-rep-gmv', '17\u00a0000\u00a0₸'), findsOneWidget);
    expect(_kpi('kpi-rep-payable', '14\u00a0250\u00a0₸'), findsOneWidget);
    expect(find.byKey(const Key('fin-rep-chart')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('fin-rep-total')), 200, scrollable: find.byType(Scrollable).last);
    expect(
      find.descendant(of: find.byKey(const Key('fin-rep-total')), matching: find.text('17\u00a0000\u00a0₸')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('fin-rep-note')), findsOneWidget);
  });

  testWidgets('finance reports tab: empty list shows the empty state', (t) async {
    await _pump(t, FinanceScreen(api: FakeOrders()..paymentItems = []));
    await t.ensureVisible(find.byKey(const Key('fin-tab-reports')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fin-tab-reports')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fin-reports-empty')), findsOneWidget);
  });

  testWidgets('finance error state retries and recovers', (t) async {
    final api = _FailingPayments();
    await _pump(t, FinanceScreen(api: api));
    expect(find.byKey(const Key('fin-error')), findsOneWidget);
    api.fail = false;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fin-error')), findsNothing);
    expect(find.byKey(const Key('payment-pay-1')), findsOneWidget);
  });

  testWidgets('payout details open as a full page with Back, not a dialog', (t) async {
    await _pump(t, FinanceScreen(api: FakeOrders()));
    await t.tap(find.byKey(const Key('fin-tab-payouts')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('payout-p1')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const Key('fin-payout-back')), findsOneWidget);
    await t.tap(find.byKey(const Key('fin-payout-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fin-payout-back')), findsNothing);
    expect(find.byKey(const Key('payout-p1')), findsOneWidget);
  });

  testWidgets('finance tabs expose selected state to assistive tech', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, FinanceScreen(api: FakeOrders()));
    final node = t.getSemantics(find.byKey(const Key('fin-tab-payments')));
    expect(node.getSemanticsData().flagsCollection.isSelected.name, 'isTrue');
    final other = t.getSemantics(find.byKey(const Key('fin-tab-reports')));
    expect(other.getSemanticsData().flagsCollection.isSelected.name, 'isFalse');
    handle.dispose();
  });

  for (final dark in [false, true]) {
    for (final lang in ['ru', 'kk', 'en']) {
      testWidgets('analytics overview + finance reports at 320dp/200% $lang dark=$dark: no overflow', (t) async {
        await _pump(
          t,
          AnalyticsScreen(
            api: FakeOrders()..extra.add(FakeOrders.orderWithPoint),
            catalog: FakeCatalog(),
            partners: FakePartners(),
          ),
          size: const Size(640, 1400),
          scale: 2,
          dark: dark,
          lang: lang,
        );
        expect(find.byKey(const Key('ana-dynamics')), findsOneWidget);
        await t.scrollUntilVisible(
          find.byKey(const Key('ana-recent-orders')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(t.takeException(), isNull);
        await _pump(
          t,
          FinanceScreen(api: FakeOrders()),
          size: const Size(640, 1400),
          scale: 2,
          dark: dark,
          lang: lang,
        );
        await t.ensureVisible(find.byKey(const Key('fin-tab-reports')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fin-tab-reports')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('analytics overview: donut shows the order total, recent orders and the no-period note', (t) async {
    await _pump(
      t,
      AnalyticsScreen(
        api: FakeOrders()..extra.add(FakeOrders.orderWithPoint),
        catalog: FakeCatalog(),
        partners: FakePartners(),
      ),
    );
    expect(find.byKey(const Key('kpi-ana-cancelled')), findsOneWidget);
    await t.scrollUntilVisible(
      find.byKey(const Key('ana-recent-orders')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('ana-recent-orders')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('ana-no-period')), 300, scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const Key('ana-no-period')), findsOneWidget);
  });
}
