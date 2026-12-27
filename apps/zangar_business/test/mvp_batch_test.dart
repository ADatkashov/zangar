import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/overview_screen.dart';
import 'package:zangar_business/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart' show FakeServices;
import 'order_fixtures.dart' show FakeApi, pump;
import 'support/order_fixture.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('business themes use the violet accent #7025EF (light) with AA text pairs', () {
    final light = businessLightTheme();
    final dark = businessDarkTheme();
    expect(light.colorScheme.primary, const Color(0xFF7025EF));
    expect(light.extension<ZangarColors>()!.primary, const Color(0xFF7025EF));
    expect(light.extension<ZangarColors>()!.confirmed.fg, const Color(0xFF7025EF));
    expect(_contrast(light.colorScheme.primary, light.colorScheme.surface), greaterThanOrEqualTo(4.5));
    expect(_contrast(light.colorScheme.onPrimaryContainer, light.colorScheme.primaryContainer), greaterThanOrEqualTo(4.5));
    expect(dark.colorScheme.primary, const Color(0xFFC4B5FD));
    expect(_contrast(dark.colorScheme.primary, dark.scaffoldBackgroundColor), greaterThanOrEqualTo(4.5));
    expect(_contrast(dark.colorScheme.onPrimaryContainer, dark.colorScheme.primaryContainer), greaterThanOrEqualTo(4.5));
  });
  testWidgets('shell: five tabs Главная/Заказы/Услуги/Команда/Профиль in order', (t) async {
    await pump(t, FakeApi([]), openQueue: false);
    for (final label in ['Главная', 'Заказы', 'Услуги', 'Команда', 'Профиль']) {
      expect(
        find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    for (final key in ['tab-overview', 'tab-queue', 'tab-services', 'tab-team', 'tab-profile']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    // Услуги opens the services tab (add-service entry lives there).
    await t.tap(find.byKey(const Key('tab-services')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('add-service')), findsOneWidget);
  });

  testWidgets('overview: ref-11 hero, quick actions and KPI tiles from real lists', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик'),
      namedOrder(OrderStatus.confirmed, 'unassigned', 'Сантехник'),
      namedOrder(OrderStatus.completed, 'done', 'Уборка'),
    ]);
    api.financeData = const PartnerFinance(
      currency: 'KZT',
      todayRevenueTenge: 156000,
      totalPayableTenge: 900000,
      succeededPayments: 12,
      refundedTenge: 0,
    );
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    expect(find.text('Добро пожаловать!'), findsOneWidget);
    expect(find.text('Добавить\nуслугу'), findsOneWidget);
    expect(find.text('График\nработы'), findsOneWidget);
    expect(find.text('Специалисты'), findsWidgets);
    expect(find.text('Аналитика'), findsOneWidget);
    for (final key in ['qa-add-service', 'qa-schedule', 'qa-team', 'qa-today']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    // KPI tiles (reference 11): new = pending, in work = open not pending,
    // waiting = confirmed without a specialist, revenue = the settlement-ledger sum.
    expect(find.text('Новых заказов'), findsOneWidget);
    expect(find.text('В работе'), findsWidgets);
    expect(find.text('Ожидают'), findsOneWidget);
    expect(find.text('Выручка'), findsOneWidget);
    expect(find.text('156\u00A0000 ₸'), findsOneWidget); // formatPrice groups with NBSP
    expect(find.text('Обзор за сегодня'), findsOneWidget);
    expect(find.text('Развивайте бизнес в ZANGAR'), findsOneWidget);
    expect(find.text('Последние заказы'), findsWidgets);
    await t.tap(find.byKey(const Key('qa-team')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('add-specialist')), findsOneWidget);
  });

  Widget hostApp(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: child,
  );

  testWidgets('overview auto-refresh: the interval reloads silently and data stays visible', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001')]);
    await t.pumpWidget(
      hostApp(
        OverviewScreen(
          api: api,
          services: FakeServices(),
          openQueue: () {},
          openServices: () {},
          openTeam: () {},
          openProfile: () {},
          openNotifications: () {},
          autoRefreshInterval: const Duration(seconds: 5),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    expect(find.text('Добро пожаловать!'), findsOneWidget);

    api.orders = [namedOrder(OrderStatus.completed, 'new', 'Уборка', number: 'Z-100001')];
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2, reason: 'the timer fired exactly one silent reload');
    expect(find.text('Добро пожаловать!'), findsOneWidget, reason: 'no skeleton/error flash during silent reload');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets('queue auto-refresh: the interval reloads without clearing the list', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001')]);
    await t.pumpWidget(hostApp(QueueScreen(api: api, autoRefreshInterval: const Duration(seconds: 5))));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    expect(find.text('Электрик'), findsWidgets);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2);
    expect(find.text('Электрик'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets('queue: status filters with counts and search narrow the server list', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001'),
      namedOrder(OrderStatus.completed, 'done', 'Сантехник', number: 'Z-100002'),
    ]);
    await pump(t, api);
    Finder pill(String key, String label, String count) => find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byWidgetPredicate((w) => w is Text && (w.data == label || w.data == count)),
    );
    expect(pill('orders-filter-all', 'Все', '2'), findsNWidgets(2));
    expect(pill('orders-filter-newOrders', 'Новые', '1'), findsNWidgets(2));
    expect(pill('orders-filter-completed', 'Завершённые', '1'), findsNWidgets(2));

    await t.tap(find.byKey(const Key('orders-search-toggle')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('orders-search')), 'сантех');
    await t.pumpAndSettle();
    expect(find.text('Сантехник'), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);

    await t.enterText(find.byKey(const Key('orders-search')), '');
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('orders-filter-cancelled')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-cancelled')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-no-results')), findsOneWidget);
    expect(find.text('Ничего не найдено'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('orders-filter-newOrders')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-newOrders')));
    await t.pumpAndSettle();
    expect(find.text('Электрик'), findsOneWidget);
    expect(find.text('Сантехник'), findsNothing);
  });

  testWidgets('queue: a connection failure shows the offline state, not a server error', (t) async {
    final api = FakeApi([])..listError = TimeoutException('timed out');
    await pump(t, api);
    expect(find.byKey(const Key('queue-offline')), findsOneWidget);
    expect(find.text('Нет подключения к интернету'), findsOneWidget);
  });
}
