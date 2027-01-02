import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_methods_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;
import 'support/fake_direct_payments.dart';

PaymentIntent _intent(String id, String status, {int refunded = 0}) => PaymentIntent(
      id: id,
      orderId: 'o1',
      orderNumber: 'Z-100043',
      status: status,
      amountTenge: 15000,
      refundedTenge: refunded,
      provider: 'mock',
      currency: 'KZT',
      createdAt: '2026-12-12T10:00:00+05:00',
      mode: 'online',
    );

class _FakePaymentsApi with OnlineModePayments implements PaymentsApi {
  final List<PaymentMethod> methodList = [
    PaymentMethod(id: 'm-kaspi', provider: 'mock', brand: 'Kaspi.kz', last4: '4587', isDefault: true),
    PaymentMethod(id: 'm-halyk', provider: 'mock', brand: 'Halyk Bank', last4: '1123', isDefault: false),
    PaymentMethod(id: 'm-card', provider: 'mock', brand: 'Банковская карта', last4: '0002', isDefault: false),
  ];

  PaymentIntent? stored;
  List<PaymentIntent> history = const [];
  int createCalls = 0;
  int _newMethods = 0;

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async => stored;

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async {
    createCalls++;
    stored = _intent('intent-$createCalls', 'created');
    return stored!;
  }

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async {
    final method = methodList.where((m) => m.id == methodId).firstOrNull ?? methodList.first;
    stored = _intent(intentId, method.last4 == '0002' ? 'failed' : 'succeeded', refunded: stored?.refundedTenge ?? 0);
    return stored!;
  }

  @override
  Future<PaymentIntent> cancel(String intentId) async {
    stored = _intent(intentId, 'cancelled', refunded: stored?.refundedTenge ?? 0);
    return stored!;
  }

  @override
  Future<List<PaymentIntent>> payments() async => history.isNotEmpty ? history : [?stored];

  @override
  Future<List<PaymentMethod>> methods() async => methodList;

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async {
    final method = PaymentMethod(id: 'm-new-${++_newMethods}', provider: 'mock', brand: brand, last4: last4, isDefault: false);
    methodList.insert(0, method);
    return method;
  }

  @override
  Future<void> deleteMethod(String methodId) async {
    methodList.removeWhere((m) => m.id == methodId);
  }
}

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(800, 1800);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: clientTheme(Brightness.light),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('only the agreed price is due even with legacy payloads', () {
    final payload = <String, dynamic>{
      'id': 'i', 'orderId': 'o', 'orderNumber': 'n', 'status': 'created',
      'amountTenge': 15000, 'refundedTenge': 0, 'provider': 'mock',
      'currency': 'KZT', 'createdAt': '2026-12-12T10:00:00Z',
    };
    expect(PaymentIntent.fromJson(payload).totalTenge, 15000);
    payload['commissionTenge'] = 1050;
    expect(PaymentIntent.fromJson(payload).totalTenge, 15000);
  });

  testWidgets('pay flow: breakdown and methods render, confirm succeeds', (t) async {
    final api = _FakePaymentsApi();
    await _pump(t, PaymentScreen(api: api, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000));

    expect(find.textContaining(formatPrice(15000)), findsWidgets);
    expect(find.text('Комиссия сервиса'), findsNothing);
    expect(find.byKey(const ValueKey('pay-method-m-kaspi')), findsOneWidget);
    await t.tap(find.byKey(const Key('pay-confirm')));
    await t.pumpAndSettle();

    expect(api.createCalls, 1);
    expect(find.byKey(const Key('pay-success')), findsOneWidget);
  });

  testWidgets('a changed server total needs a new tap before confirmation', (t) async {
    final api = _FakePaymentsApi();
    await _pump(t, PaymentScreen(api: api, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 14000));
    await t.tap(find.byKey(const Key('pay-confirm')));
    await t.pumpAndSettle();
    expect(api.stored?.status, 'created');
    expect(find.text(formatPrice(15000)), findsWidgets);
    await t.tap(find.byKey(const Key('pay-confirm')));
    await t.pumpAndSettle();
    expect(api.stored?.status, 'succeeded');
    expect(api.createCalls, 1);
  });

  testWidgets('declined method fails honestly, retry with another method succeeds', (t) async {
    final api = _FakePaymentsApi();
    await _pump(t, PaymentScreen(api: api, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000));

    await t.tap(find.byKey(const ValueKey('pay-method-m-card'))); // last4 0002 declines in the mock
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pay-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pay-failed')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('pay-method-m-kaspi')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pay-retry')));
    await t.pumpAndSettle();
    expect(api.createCalls, 2);
    expect(find.byKey(const Key('pay-success')), findsOneWidget);
  });

  testWidgets('methods screen adds and deletes a saved method', (t) async {
    final api = _FakePaymentsApi();
    await _pump(t, PaymentMethodsScreen(api: api));

    expect(find.textContaining('4587'), findsOneWidget);
    await t.tap(find.byKey(const Key('method-add-toggle')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('method-brand')), 'Test Card');
    await t.enterText(find.byKey(const Key('method-last4')), '4242');
    await t.tap(find.byKey(const Key('method-add')));
    await t.pumpAndSettle();
    expect(find.textContaining('4242'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('method-delete-m-new-1')));
    await t.pumpAndSettle();
    expect(find.textContaining('4242'), findsNothing);
  });

  testWidgets('history renders paid and partially refunded rows', (t) async {
    final api = _FakePaymentsApi()
      ..history = [
        _intent('p1', 'succeeded'),
        _intent('p2', 'partially_refunded', refunded: 1000),
      ];
    await _pump(t, PaymentHistoryScreen(api: api));

    expect(find.textContaining('Z-100043'), findsWidgets);
    expect(find.textContaining(formatPrice(1000)), findsOneWidget);
  });
}
