import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/support/support_api.dart';
import 'package:zangar_control/ui/finance_v31.dart';
import 'package:zangar_control/ui/moderation_specialist_view.dart';
import 'package:zangar_control/ui/ops/manual_returns_view.dart';
import 'package:zangar_control/ui/support_order_block.dart';
import 'package:zangar_control/ui/support_reply_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ops_screens_test.dart' show FakeFinance;
import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart' show setView;
import 'support_test.dart' show FakeSupport;
import 'wiring_screens_test.dart' show FakePage, FakeRequests;

/// What the phone cards of CT-HS-073, 027 and 063 draw (Figma 127:245945, 127:246117, 127:250413).
class _Support extends FakeSupport implements SupportOrderProvider {
  @override
  SupportOrderSource get orderSource => (orders: FakeOrders(), page: FakePage(), finance: FakeFinance());
}

class _Partners implements PartnersApi {
  @override
  Future<List<Partner>> partners() async => const [Partner(id: 'p1', name: 'Мастер ТОО', specialistsCount: 6, servicesCount: 12, ordersCount: 184)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester t, Widget home) async {
  await setView(t, const Size(390, 1600), locale: 'ru');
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
  testWidgets('a support request shows its order with status, amount and the way to it, and no request facts', (t) async {
    final request = SupportRequest(id: 'aaaaaaaa-1', category: 'payment', message: 'Двойная оплата', createdAt: DateTime(2026, 12, 8), orderNumber: 'Z-1');
    await _pump(t, SupportReplyScreen(request: request, api: _Support()));
    expect(find.text('Заказ №Z-1'), findsOneWidget);
    expect(find.text('Статус'), findsOneWidget);
    expect(find.text('Сумма'), findsOneWidget);
    expect(find.text('Оплата'), findsWidgets);
    expect(find.byKey(const Key('support-open-order')), findsOneWidget);
    expect(find.byKey(const Key('support-facts')), findsNothing);
    expect(find.byKey(const Key('support-linked')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a phone specialist record carries the company block', (t) async {
    await _pump(
      t,
      Scaffold(
        body: SpecialistModerationView(api: FakeRequests(), partners: _Partners(), tabs: const []),
      ),
    );
    await t.tap(find.byKey(const Key('spq-r1')).first);
    await t.pumpAndSettle();
    expect(find.text('184'), findsOneWidget);
    expect(find.byKey(const Key('spq-open-company')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the two notes on payment returns stay under an empty list', (t) async {
    final FinanceApi finance = FakeFinance()..returns = <PaymentReturn>[];
    await _pump(
      t,
      V31Surface(
        child: Scaffold(body: ManualReturnsView(api: finance, direct: true)),
      ),
    );
    expect(find.byKey(const Key('ops-empty')), findsOneWidget);
    expect(find.text('Возвраты платежей'), findsOneWidget);
    expect(find.textContaining('ZANGAR не принимает'), findsOneWidget);
  });
}
