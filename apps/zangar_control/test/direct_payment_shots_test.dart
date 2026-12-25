import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/order_detail_screen.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_control/ui/ops/payment_card.dart';

import 'ops_screens_test.dart' show FakeCases, FakeFinance, caseDetail, manualReturn;
import 'orders_test.dart' show FakeOrders;
import 'support/shot.dart';
import 'ui_test.dart' show FakeApi;

/// Opt-in captures of the direct payment screens (refs 096, 031, 029 on the 1425x941 content canvas and a 390 phone).
FakeFinance _direct() => FakeFinance()
  ..mode = 'direct'
  ..returns = [manualReturn(), manualReturn(id: 'r2', state: 'requested', disputeId: 'd1')];

Future<void> Function(WidgetTester) _tab(String key) => (t) async {
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
};

void main() {
  const wide = Size(1425, 941);
  const phone = Size(390, 844);
  final screens = <String, (Widget Function(), String?)>{
    'payments': (() => FinanceScreen(api: FakeOrders(), finance: _direct()), null),
    'returns': (() => FinanceScreen(api: FakeOrders(), finance: _direct()), 'fin-tab-returns'),
    'reconciliation': (() => FinanceScreen(api: FakeOrders(), finance: _direct()), 'fin-tab-reconciliation'),
    'mode': (() => FinanceScreen(api: FakeOrders(), finance: _direct()), 'fin-tab-mode'),
    'card': (() => PaymentCardScreen(api: _direct(), intentId: 'p1'), null),
    'order-tab': (
      () => OrderDetailScreen(
        order: ControlOrder(
          id: 'o1',
          orderNumber: 'Z-100045',
          serviceTitle: 'Замена крана',
          partnerName: 'Мастерская «Дом в порядке»',
          status: 'completed',
          slot: DateTime(2026, 12, 12, 10),
          street: 'ул. Абая, 1',
          apartment: '4',
          createdAt: DateTime(2026, 12, 11),
          paymentIntentId: 'p1',
        ),
        api: FakeOrders(),
        finance: _direct(),
      ),
      'tab-payment',
    ),
    'dispute': (
      () => DisputeScreen(
        dispute: Dispute(
          id: 'd1',
          bookingId: 'b1',
          reason: 'quality',
          description: 'После ремонта протекает кран.',
          status: DisputeStatus.open,
          createdAt: DateTime(2026, 12, 12, 9),
        ),
        api: FakeApi([]),
        cases: FakeCases()..current = caseDetail(mode: 'direct'),
      ),
      null,
    ),
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode, lang) in [
      ('light', wide, ThemeMode.light, 'ru'),
      ('dark', wide, ThemeMode.dark, 'kk'),
      ('phone', phone, ThemeMode.light, 'ru'),
    ]) {
      testWidgets('capture direct ${e.key} $suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(
          t,
          'direct-${e.key}-$suffix',
          e.value.$1(),
          logical: size,
          mode: mode,
          locale: Locale(lang),
          settle: e.value.$2 == null ? null : _tab(e.value.$2!),
        );
      });
    }
  }
}
