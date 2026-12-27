import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:zangar_control/orders/orders_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_design/zangar_design.dart';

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
    home: FinanceScreen(api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('CSV neutralizes spreadsheet expressions and preserves field boundaries', (t) async {
    final api = FakeOrders()..paymentItems = [
      const ControlPayment(intentId: 'p', orderId: 'o', orderNumber: 'Z-1',
        serviceTitle: '  =1+2', partnerName: '@partner,"name"\rnext', status: 'succeeded',
        provider: 'mock', amountTenge: 100, commissionTenge: 10, refundedTenge: 0),
    ];
    await _pump(t, api);
    await t.tap(find.byKey(const Key('fin-export')));
    await t.pumpAndSettle();
    final csv = t.widget<SelectableText>(find.byKey(const Key('fin-export-text'))).data!;
    expect(csv, contains("\r\np,,Z-1,'  =1+2,\"'@partner,\"\"name\"\"\rnext\",succeeded,mock,100,10,0,KZT"));
    String? copied;
    if (!kIsWeb) {
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    }
    await t.tap(find.byKey(const Key('fin-export-save')));
    if (kIsWeb) await t.pump(const Duration(seconds: 31));
    await t.pumpAndSettle();
    if (!kIsWeb) expect(copied, csv);
    expect(find.byKey(const Key('fin-export-text')), findsNothing);
  });
  testWidgets('payments list: KPI sums, refunds segment, details dialog with settlement', (t) async {
    final api = FakeOrders();
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-fin-total')), findsOneWidget);
    expect(find.byKey(const Key('payment-pay-1')), findsOneWidget);
    expect(find.byKey(const Key('payment-pay-2')), findsOneWidget);
    expect(find.textContaining('12\u00a0000\u00a0₸'), findsWidgets);

    await t.tap(find.byKey(const Key('fin-seg-refunds')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payment-pay-2')), findsOneWidget);
    expect(find.byKey(const Key('payment-pay-1')), findsNothing);

    await t.enterText(find.byKey(const Key('fin-search')), 'cleanhome');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payment-pay-2')), findsOneWidget);

    await t.tap(find.byKey(const Key('payment-pay-2')));
    await t.pumpAndSettle();
    expect(find.text('Детали платежа'), findsOneWidget);
    expect(find.textContaining('11\u00a0400\u00a0₸'), findsWidgets);
    expect(api.calls, contains('settlement:pay-2'));
  });

  testWidgets('payouts tab: per-partner accruals and legs dialog', (t) async {
    final api = FakeOrders();
    await _pump(t, api);
    await t.tap(find.byKey(const Key('fin-tab-payouts')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payout-p1')), findsOneWidget);
    expect(find.byKey(const Key('payout-p2')), findsOneWidget);
    expect(find.textContaining('11\u00a0400\u00a0₸'), findsWidgets);

    await t.enterText(find.byKey(const Key('pay-search')), 'clean');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('payout-p1')), findsNothing);
    expect(find.byKey(const Key('payout-p2')), findsOneWidget);

    await t.tap(find.byKey(const Key('payout-p2')));
    await t.pumpAndSettle();
    expect(find.text('Начисления партнёра'), findsOneWidget);
    expect(find.textContaining('Z-1002'), findsWidgets);
    expect(api.calls, contains('payoutLegs:p2'));
  });

  testWidgets('CSV export dialog contains the loaded payments', (t) async {
    await _pump(t, FakeOrders());
    await t.tap(find.byKey(const Key('fin-export')));
    await t.pumpAndSettle();
    final text = t.widget<SelectableText>(find.byKey(const Key('fin-export-text'))).data!;
    expect(text, contains('intentId,createdAt,orderNumber'));
    expect(text, contains('pay-1'));
    expect(text, contains('Z-1001'));
    expect(text, contains('12000'));
  });

  testWidgets('empty payments list shows the empty state', (t) async {
    final api = FakeOrders()..paymentItems = [];
    await _pump(t, api);
    expect(find.byKey(const Key('fin-empty')), findsOneWidget);
  });
}
