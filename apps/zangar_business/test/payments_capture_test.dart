import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/payments/payments_api.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/payment_settings_screen.dart';
import 'package:zangar_business/ui/payments_screen.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/order_fixture.dart';
import 'support/payments_server.dart';
import 'support/shot.dart';

class _PayingApi extends FakeApi implements PaymentsProvider {
  _PayingApi(super.orders, this.server);
  final PaymentsServer server;
  @override
  PaymentsApi get payments => server.api;
}

/// Direct-payment screens on the reference canvas (no dedicated owner reference exists; compared with
/// refs 14, 19 and 64 for the visual language).
void main() {
  /// Renders [screen] as a pushed route (back arrow as in the app).
  Widget pushed(Widget screen) => Navigator(
    onGenerateInitialRoutes: (_, _) => [
      MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
      MaterialPageRoute<void>(builder: (_) => screen),
    ],
  );

  Future<void> open(WidgetTester t, String key) async {
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  for (final (mode, locale) in [(ThemeMode.light, 'ru'), (ThemeMode.dark, 'kk')]) {
    final suffix = '${mode.name}-$locale';
    PaymentOrderScreen order(PaymentsServer s) => PaymentOrderScreen(api: s.api, orderId: 'o1', orderNumber: 'HS-45829', serviceTitle: 'Замена смесителя');

    testWidgets('payments hub $suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'pay-hub-$suffix', pushed(PaymentsScreen(api: PaymentsServer().api)), mode: mode, locale: Locale(locale));
    });
    testWidgets('payment settings $suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'pay-settings-$suffix', pushed(PaymentSettingsScreen(api: PaymentsServer().api)), mode: mode, locale: Locale(locale));
    });
    testWidgets('payment awaiting $suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'pay-order-$suffix', pushed(order(PaymentsServer())), mode: mode, locale: Locale(locale));
    });
    testWidgets('payment confirm sheet $suffix', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'pay-confirm-$suffix', order(PaymentsServer()), mode: mode, locale: Locale(locale), settle: (t) => open(t, 'pay-confirm'));
    });
    testWidgets('payment received with return $suffix', skip: !shotsEnabled, (t) async {
      final server = PaymentsServer(status: 'succeeded')..returns = [PaymentsServer.returnJson('requested')];
      await captureScreen(t, 'pay-received-$suffix', pushed(order(server)), mode: mode, locale: Locale(locale));
    });
    testWidgets('completed order with payment $suffix', skip: !shotsEnabled, (t) async {
      final o = namedOrder(OrderStatus.completed, 'o1', 'Сантехник', number: 'HS-45829');
      await captureScreen(t, 'pay-on-order-$suffix', OrderScreen(order: o, api: _PayingApi([o], PaymentsServer())), mode: mode, locale: Locale(locale));
    });
  }
}
