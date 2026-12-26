import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/today_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart' show FakeServices;
import 'support/shot.dart';

/// Opt-in design capture of the orders list (ref 16); no-op without the ZANGAR_SHOTS env vars.
void main() {
  testWidgets('capture orders list + overview', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    Order o(String id, OrderStatus st, String num, String title, String street, int price, DateTime slot) => Order(
        id: id, status: st, serviceId: 'svc', serviceTitle: title, slot: slot, street: street, apartment: '-', version: 1,
        orderNumber: num, priceType: 'fixed', priceFrom: price, currency: 'KZT');
    final svc = FakeServices(const [OfferService(id: 'svc', title: 'Замена смесителя', summary: '', priceFrom: 8000, masterName: 'Ерлан', included: [], workStart: '09:00', workEnd: '18:00', slotMinutes: 60, active: true, categoryId: 'c1')]);
    final a = FakeApi([
      o('l1', OrderStatus.pending, 'HS-45828', 'Замена смесителя', 'Алматы, ул. Абая, 150', 18000, today.add(const Duration(hours: 14, minutes: 20))),
      o('l2', OrderStatus.inProgress, 'HS-45824', 'Установка розетки', 'Алматы, ул. Сатпаева, 45', 12000, today.add(const Duration(hours: 13, minutes: 5))),
      o('l3', OrderStatus.confirmed, 'HS-45819', 'Покраска стен', 'Алматы, пр. Достык, 98', 85000, today.add(const Duration(hours: 11, minutes: 30))),
      o('l4', OrderStatus.completed, 'HS-45817', 'Устранение протечки', 'Алматы, ул. Навои, 23', 15000, today.subtract(const Duration(hours: 4, minutes: 50))),
      o('l5', OrderStatus.completed, 'HS-45816', 'Замена автомата', 'Алматы, ул. Жандосова, 77', 22000, today.subtract(const Duration(hours: 6, minutes: 20))),
    ]);
    a.financeData = const PartnerFinance(currency: 'KZT', todayRevenueTenge: 156000, totalPayableTenge: 0, succeededPayments: 12, refundedTenge: 0);
    await captureScreen(t, 'today', TodayScreen(api: a, services: svc, now: now));
    await captureScreen(t, 'tab_overview', HomeShell(api: a, services: svc, onSignOut: () {}), settle: (t) async => t.pumpAndSettle());
    await captureScreen(t, 'orders_list', HomeShell(api: a, services: svc, onSignOut: () {}), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-queue')));
      await t.pumpAndSettle();
    });
  });
}
