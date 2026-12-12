import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ui_test.dart' show FakeApi, pump;

Order namedOrder(OrderStatus status, String id, String title, {String? specialistId, String number = ''}) => Order(
      id: id,
      status: status,
      serviceTitle: title,
      slot: DateTime(2026, 12, 8, 10),
      street: 'Абая 10',
      apartment: '25',
      version: 1,
      specialistId: specialistId,
      specialistName: specialistId == null ? null : 'Ерлан',
      serviceId: 'svc1',
      orderNumber: number,
    );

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

  testWidgets('overview: greeting, quick actions and attention metrics from real lists', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик'),
      namedOrder(OrderStatus.confirmed, 'unassigned', 'Сантехник'),
      namedOrder(OrderStatus.completed, 'done', 'Уборка'),
    ]);
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    expect(find.text('Здравствуйте'), findsOneWidget);
    expect(find.text('Быстрые действия'), findsOneWidget);
    for (final key in ['qa-add-service', 'qa-schedule', 'qa-team', 'qa-today']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    Future<void> metric(String label, String value) async {
      final row = find.ancestor(of: find.text(label), matching: find.byType(Row));
      expect(find.descendant(of: row, matching: find.text(value)), findsOneWidget, reason: '$label=$value');
    }

    await metric('Требуют назначения', '1');
    await metric('Требуют внимания', '2');
    await t.tap(find.byKey(const Key('qa-team')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('add-specialist')), findsOneWidget);
  });

  testWidgets('queue: status filters with counts and search narrow the server list', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001'),
      namedOrder(OrderStatus.completed, 'done', 'Сантехник', number: 'Z-100002'),
    ]);
    await pump(t, api);
    expect(find.text('Все (2)'), findsOneWidget);
    expect(find.text('Новые (1)'), findsOneWidget);
    expect(find.text('Завершённые (1)'), findsOneWidget);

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

  testWidgets('reviews: aggregates per-order reviews of completed orders only', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010'),
      namedOrder(OrderStatus.completed, 'done2', 'Сантехник', number: 'Z-100011'),
      namedOrder(OrderStatus.pending, 'new', 'Уборка'),
    ]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Отлично', createdAt: DateTime(2026, 12, 9, 12)),
    );
    api.feedbackById['done2'] = OrderFeedback(
      review: OrderReview(rating: 3, comment: 'Нормально', createdAt: DateTime(2026, 12, 10, 12)),
    );
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(find.byKey(const Key('review-card-done2')), findsOneWidget);
    expect(find.text('4.0 / 5 · 2'), findsOneWidget);
    expect(find.text('Отлично'), findsOneWidget);
    expect(api.calls, contains('feedback:done1'));
    expect(api.calls, isNot(contains('feedback:new')));
  });

  testWidgets('reviews: honest empty state when the server returns no reviews', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик')]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    expect(find.text('Отзывов пока нет'), findsOneWidget);
  });

  testWidgets('reviews screen lays out at 320 dp / 200% text in dark theme', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010')]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Очень длинный комментарий отзыва клиента для проверки переноса текста', createdAt: DateTime(2026, 12, 9, 12)),
    );
    await pump(t, api, openQueue: false, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('open-reviews')),
      100,
      scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first,
    );
    await t.ensureVisible(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('review-card-done1')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
