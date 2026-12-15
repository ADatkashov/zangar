import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_control/disputes/models.dart' show Dispute, DisputeStatus, ThreadMessage;
import 'package:zangar_control/orders/orders_api.dart' show ControlEstimate, ControlEstimateLine;
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// Visual captures of the Control shell against design/home-services/control
/// (canvas 1672x941, logical 1440x900). Opt-in: skipped unless ZANGAR_SHOTS,
/// ZANGAR_FONTS and ZANGAR_DESIGN_FONTS are set (see test/support/shot.dart).
Widget _shell() => ControlShell(
      api: FakeApi([dispute()]),
      partners: FakePartners(),
      support: FakeSupport(),
      catalog: FakeCatalog(),
      orders: FakeOrders(),
      settings: AppSettings(),
      onSignOut: () {},
    );

Future<void> Function(WidgetTester) _go(String key) => (WidgetTester t) async {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    };

void main() {
  testWidgets('capture overview', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-light', _shell());
  });

  testWidgets('capture overview dark', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-dark', _shell(), mode: ThemeMode.dark);
  });

  testWidgets('capture orders', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-orders-light', _shell(), settle: _go('tab-orders'));
  });

  testWidgets('capture finance blocked', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-finance-light', _shell(), settle: _go('tab-finance'));
  });

  testWidgets('capture disputes', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-disputes-light', _shell(), settle: _go('tab-disputes-support'));
  });

  testWidgets('capture order detail', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-order-detail-light',
      OrderDetailScreen(order: FakeOrders.order, api: FakeOrders()),
    );
  });

  testWidgets('capture order estimate', skip: !shotsEnabled, (t) async {
    final api = FakeOrders()
      ..estimatesData = [
        ControlEstimate(
          id: 'e1',
          kind: 'estimate',
          title: 'Смеситель и работа',
          amountTenge: 18000,
          status: 'approved',
          createdAt: DateTime(2026, 12, 12, 13),
          decidedAt: DateTime(2026, 12, 12, 13, 42),
          lines: [
            ControlEstimateLine(id: 'l1', kind: 'service', title: 'Демонтаж старого смесителя', qty: 1, unit: 'шт', unitPriceTenge: 3000, lineTotalTenge: 3000),
            ControlEstimateLine(id: 'l2', kind: 'service', title: 'Установка нового смесителя', qty: 1, unit: 'шт', unitPriceTenge: 7000, lineTotalTenge: 7000),
            ControlEstimateLine(id: 'l3', kind: 'material', title: 'Смеситель', qty: 1, unit: 'шт', unitPriceTenge: 8000, lineTotalTenge: 8000),
          ],
        ),
        ControlEstimate(
          id: 'e2',
          kind: 'extra',
          title: 'Дополнительные работы',
          amountTenge: 6000,
          status: 'approved',
          createdAt: DateTime(2026, 12, 12, 14),
          decidedAt: DateTime(2026, 12, 12, 14, 5),
          lines: [
            ControlEstimateLine(id: 'l4', kind: 'service', title: 'Замена гибкой подводки (комплект)', qty: 1, unit: 'шт', unitPriceTenge: 4500, lineTotalTenge: 4500),
            ControlEstimateLine(id: 'l5', kind: 'service', title: 'Герметизация соединений', qty: 1, unit: 'шт', unitPriceTenge: 1500, lineTotalTenge: 1500),
          ],
        ),
      ];
    await captureScreen(
      t,
      'ctrl-order-estimate-light',
      OrderDetailScreen(order: FakeOrders.order, api: api),
      settle: (t) async {
        await t.tap(find.byKey(const Key('tab-estimate')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture dispute detail', skip: !shotsEnabled, (t) async {
    final api = FakeApi([])
      ..thread = [
        ThreadMessage(id: 'm1', authorRole: 'consumer', body: 'После ремонта кран продолжает протекать. Прошу устранить проблему или вернуть оплату.', createdAt: DateTime(2026, 12, 11, 16, 50)),
        ThreadMessage(id: 'm2', authorRole: 'pro', body: 'Исполнитель не согласен, считает работу выполненной', createdAt: DateTime(2026, 12, 11, 17, 20)),
      ];
    final dispute = Dispute(
      id: 'd-100284',
      bookingId: 'b-100546',
      reason: 'quality',
      description: 'Клиент утверждает, что услуга выполнена некачественно: после ремонта протекает кран.',
      status: DisputeStatus.open,
      createdAt: DateTime(2026, 12, 11, 16, 47),
      orderNumber: 'Z-100546',
      serviceTitle: 'Установка смесителя',
      partnerName: 'ИП «МастерДом»',
      specialistName: 'Тулешов Нурлан',
      priceType: 'fixed',
      priceFrom: 24000,
      currency: 'KZT',
      slot: DateTime(2026, 12, 11, 15, 30),
      completedAt: DateTime(2026, 12, 11, 15, 30),
    );
    await captureScreen(
      t,
      'ctrl-dispute-detail-light',
      DisputeScreen(dispute: dispute, api: api),
    );
  });

  testWidgets('capture access denied', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-access-denied-light',
      AccessDeniedScreen(onHome: () {}, onSettings: () {}),
    );
  });

  testWidgets('capture overview kk', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ctrl-overview-kk', _shell(), locale: const Locale('kk'));
  });
}
