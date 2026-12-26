import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_business/ui/service_stats_screen.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';
import 'service_fixtures.dart';
import 'support/shot.dart';

FakeServices _svc() => FakeServices([
  offer(id: 's1', title: 'Сантехника'),
  offer(id: 's2', title: 'Электрика', price: 5000),
  offer(id: 's3', title: 'Ремонт кондиционеров', moderation: 'pending', price: 8000),
  offer(id: 's4', title: 'Отделочные работы', active: false, price: 10000),
  offer(id: 's5', title: 'Мелкий ремонт', archived: true, active: false, price: 3000),
])..analyticsData = ServiceAnalytics(
  serviceId: 's1',
  days: 30,
  views: 246,
  orders: 12,
  completed: 9,
  cancelled: 1,
  declined: 2,
  revenueTenge: 96000,
  daily: [for (var i = 0; i < 30; i++) ServiceDailyPoint(date: '2026-12-${(i + 1).toString().padLeft(2, '0')}', views: 14 + (i * 3) % 9 + i ~/ 2, orders: i % 3 == 0 ? 1 : 0)],
);

/// Opt-in design captures of the services lifecycle screens (no-ops without the env vars).
void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final sfx = mode == ThemeMode.dark ? '_dark' : '';
    testWidgets('capture svc list $mode', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'svc_list$sfx', ServicesScreen(api: _svc()), mode: mode);
    });
    testWidgets('capture svc archive $mode', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'svc_archive$sfx', ServicesScreen(api: _svc()), mode: mode, settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('svc-filter-archive')));
        await t.pumpAndSettle();
      });
    });
    testWidgets('capture svc status $mode', skip: !shotsEnabled, (t) async {
      final api = _svc();
      await captureScreen(t, 'svc_status$sfx', ServiceStatusScreen(api: api, offer: api.items.first, categoryName: 'Сантехника'), mode: mode);
    });
    testWidgets('capture svc stats $mode', skip: !shotsEnabled, (t) async {
      final api = FakeServices([offer(id: 'svc1', title: 'Замена смесителя')])
        ..analyticsData = ServiceAnalytics(
          serviceId: 'svc1',
          days: 7,
          views: 246,
          orders: 12,
          completed: 9,
          cancelled: 1,
          declined: 2,
          revenueTenge: 96000,
          daily: [for (final (i, v) in [14, 24, 28, 22, 34, 33, 48].indexed) ServiceDailyPoint(date: '2026-12-0${i + 2}', views: v, orders: 1)],
        );
      final now = CityTime.now();
      Order priced(String id, OrderStatus status, DateTime slot, String number) => Order(
        id: id,
        status: status,
        serviceTitle: 'Замена смесителя',
        slot: slot,
        street: 'Абая 10',
        apartment: '25',
        version: 1,
        serviceId: 'svc1',
        orderNumber: number,
        priceType: 'fixed',
        priceFrom: 8000,
      );
      final orders = FakeApi([
        priced('a', OrderStatus.completed, DateTime(now.year, now.month, now.day, 9, 24), 'Z-54892'),
        priced('b', OrderStatus.inProgress, DateTime(now.year, now.month, now.day - 1, 18, 7), 'Z-54890'),
        priced('c', OrderStatus.completed, DateTime(2026, 12, 2, 12), 'Z-54001'),
      ]);
      await captureScreen(
        t,
        'svc_stats$sfx',
        OrdersScope(api: orders, child: ServiceStatsScreen(api: api, offer: api.items.first, categoryName: 'Сантехника')),
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('svc-stats-period-7')));
          await t.pumpAndSettle();
        },
      );
    });
    for (final step in [1, 2]) {
      testWidgets('capture svc wizard step ${step + 1} $mode', skip: !shotsEnabled, (t) async {
        await captureScreen(t, 'svc_wizard${step + 1}$sfx', ServiceWizardScreen(api: _svc(), initialCategory: 'c1'), mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          Future<void> next() async {
            await t.tap(find.byKey(const Key('wiz-next')));
            await t.pumpAndSettle();
          }

          await next(); // category -> details
          if (step == 1) {
            await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
            await t.enterText(find.byKey(const Key('svc-summary')), 'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.');
          }
          if (step == 2) {
            await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
            await t.enterText(find.byKey(const Key('svc-summary')), 'Демонтаж старого смесителя.');
            await t.enterText(find.byKey(const Key('svc-master')), 'Ерлан');
            await next(); // details -> price
          }
          if (step == 2) {
            await t.enterText(find.byKey(const Key('svc-price')), '8000');
            await t.tap(find.byKey(const Key('svc-visit-check')));
            await t.pumpAndSettle();
            await t.enterText(find.byKey(const Key('svc-visit-fee')), '1000');
          }
          await t.pumpAndSettle();
        });
      });
    }
  }
}
