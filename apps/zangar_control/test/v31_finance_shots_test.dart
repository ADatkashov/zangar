import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_control/ui/finance_screen.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'ops_screens_test.dart' show FakeFinance, manualReturn, row;
import 'orders_test.dart' show FakeOrders;
import 'support/shot.dart';

/// Opt-in captures of finance and analytics against the V3.1 frames (content area of a 1440x900 window:
/// 1184x836, and a 390 phone).
const _desk = Size(1184, 836);
const _phone = Size(390, 844);

const _services = ['Генеральная уборка', 'Замена розетки', 'Сборка шкафа', 'Замена крана'];
const _partners = ['Чисто Дом', 'ЭлектроДом', 'МебельСервис', 'СанТехПро'];
const _statuses = ['succeeded', 'succeeded', 'failed', 'processing', 'partially_refunded', 'refunded'];
const _amounts = [14000, 24000, 4000, 12000, 6000, 4000];

class _Finance extends FakeFinance {
  _Finance() {
    mode = 'direct';
    returns = [manualReturn(), manualReturn(id: 'r2', state: 'requested')];
  }

  /// Direct payment accrues nothing.
  @override
  Future<FinancePayoutPage> payouts({String q = '', DateTime? from, DateTime? to, int limit = 20, int offset = 0}) async =>
      (total: 0, payableTenge: 0, clawbackTenge: 0, netTenge: 0, items: <FinancePayout>[]);

  FinancePayment _item(int i) {
    final p = row(
      id: 'p${i + 1}',
      status: _statuses[i],
      mode: 'direct',
      method: 'kaspi_qr',
      confirmedByRole: _statuses[i] == 'succeeded' ? 'business' : null,
    );
    return (
      intentId: p.intentId,
      orderId: p.orderId,
      orderNumber: 'Z-1010${66 - i * 5}',
      serviceTitle: _services[i % 4],
      partnerId: p.partnerId,
      partnerName: _partners[i % 4],
      status: p.status,
      provider: p.provider,
      amountTenge: _amounts[i],
      commissionTenge: 0,
      refundedTenge: _statuses[i] == 'refunded' ? 4000 : (_statuses[i] == 'partially_refunded' ? 2000 : 0),
      currency: p.currency,
      createdAt: DateTime(2026, 12, 30 - i, 20 - i, 55),
      mode: p.mode,
      method: p.method,
      confirmedByRole: p.confirmedByRole,
      confirmedAt: p.confirmedAt,
      openReturns: 0,
      discountTenge: 0,
      promoCode: null,
    );
  }

  @override
  Future<FinancePaymentPage> payments({
    String? status,
    String? provider,
    String? partnerId,
    String? mode,
    String? method,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async => (
    total: 6,
    summary: (
      payments: 486,
      capturedTenge: 4860000,
      commissionTenge: 0,
      refundedTenge: 62000,
      byStatus: {'succeeded': 470, 'failed': 3},
      awaitingConfirmation: 4,
    ),
    items: [for (var i = 0; i < 6; i++) _item(i)],
  );
}

class _Orders extends FakeOrders {
  _Orders() {
    paymentItems = [
      for (var i = 0; i < 40; i++)
        ControlPayment(
          intentId: 'pay-$i',
          orderId: 'o$i',
          orderNumber: 'Z-${1000 + i}',
          serviceTitle: _services[i % 4],
          partnerName: _partners[i % 4],
          status: i % 13 == 0 ? 'partially_refunded' : 'succeeded',
          provider: 'direct',
          amountTenge: 9000 + (i % 7) * 3000,
          commissionTenge: 0,
          refundedTenge: i % 13 == 0 ? 2000 : 0,
          createdAt: DateTime.now().subtract(Duration(days: i % 7, hours: 1)),
        ),
    ];
  }

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async => [
    for (var i = 0; i < 90; i++)
      ControlOrder(
        id: 'o$i',
        orderNumber: 'Z-${100400 + i}',
        serviceTitle: _services[(i * i) % 4],
        partnerName: _partners[(i % 9) % 4],
        status: i % 9 == 0 ? 'cancelled' : 'completed',
        slot: DateTime.now(),
        street: 'ул. Абая, 1',
        apartment: '4',
        city: i % 3 == 0 ? 'astana' : 'almaty',
        createdAt: DateTime.now().subtract(Duration(days: (i * 7) % 14)),
      ),
  ];
}

Future<void> Function(WidgetTester) _taps(List<String> keys) => (t) async {
  await t.pumpAndSettle();
  for (final key in keys) {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }
};

void main() {
  Widget finance() => FinanceScreen(api: _Orders(), finance: _Finance());
  Widget analytics() => AnalyticsScreen(api: _Orders(), catalog: FakeCatalog(), partners: FakePartners());
  final screens = <String, (Widget Function(), List<String>)>{
    'payments': (finance, ['payment-p2']),
    'returns': (finance, ['fin-tab-returns']),
    'reconciliation': (finance, ['fin-tab-reconciliation']),
    'reports': (finance, ['fin-tab-reports']),
    'mode': (finance, ['fin-tab-mode']),
    'analytics': (analytics, []),
    'payouts': (() => FinanceScreen(api: _Orders(), finance: FakeFinance()), ['fin-tab-payouts']),
    'payouts-direct': (() => FinanceScreen(api: _Orders(), finance: _Finance()), ['fin-tab-payouts']),
    'payout': (() => FinanceScreen(api: _Orders(), finance: FakeFinance()), ['fin-tab-payouts', 'payout-c1']),
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode) in [
      ('', _desk, ThemeMode.light),
      if (e.key == 'payments' || e.key == 'analytics') ('-dark', _desk, ThemeMode.dark),
      ('-phone', _phone, ThemeMode.light),
    ]) {
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(
          t,
          '${e.key}$suffix',
          e.value.$1(),
          logical: size,
          mode: mode,
          // The side panel opens only where there is room for it.
          settle: _taps(suffix == '-phone' && e.key == 'payments' ? [] : e.value.$2),
        );
      });
    }
  }
}
