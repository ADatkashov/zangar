import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/complete_order_screen.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

/// Opt-in design capture of the full-screen «Complete order» (ref 28); no-op without the ZANGAR_SHOTS env vars.
void main() {
  Order inProgress() => Order(
        id: 'c1', status: OrderStatus.inProgress, serviceId: 'svc1', serviceTitle: 'Замена смесителя', slot: DateTime(2026, 12, 14, 15),
        street: 'Алматы, ул. Абая, 150', apartment: '32', version: 3, specialistId: 'sp1', specialistName: 'Ерлан К.',
        orderNumber: 'HS-45829', priceType: 'fixed', priceFrom: 18000, currency: 'KZT');

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture complete order (${mode.name})', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'complete_order_${mode.name}', CompleteOrderScreen(order: inProgress(), api: FakeApi([inProgress()])), mode: mode, settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('complete-attest')));
        await t.pumpAndSettle();
      });
    });
  }
}
