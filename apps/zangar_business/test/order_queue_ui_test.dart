import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/decline_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';
import 'support/order_fixture.dart';

void main() {
  testWidgets('queue: open orders first, status in text, loaded from the server', (t) async {
    final api = FakeApi([
      order(OrderStatus.completed, id: 'done', slot: DateTime(2026, 12, 7, 9)),
      order(OrderStatus.pending, id: 'new', slot: DateTime(2026, 12, 9, 9)),
    ]);
    await pump(t, api);
    expect(find.text('Ожидает решения'), findsOneWidget);
    expect(find.text('Выполнен'), findsOneWidget);
    expect(t.getTopLeft(find.byKey(const Key('order-new'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('order-done'))).dy));
  });

  testWidgets('list: decision countdown first, days as sections, one tag per row', (t) async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 0);
    final api = FakeApi([
      order(OrderStatus.confirmed, id: 'free', slot: today),
      namedOrder(OrderStatus.pending, 'fresh', 'Электрик', number: 'Z-1', decisionDeadline: now.add(const Duration(minutes: 6))),
    ]);
    await pump(t, api);
    expect(find.text('6 мин'), findsOneWidget);
    expect(find.text('Без мастера'), findsOneWidget);
    double top(Finder f) => t.getTopLeft(f).dy;
    expect(top(find.text('Ждут решения')), lessThan(top(find.byKey(const Key('order-fresh')))));
    expect(top(find.byKey(const Key('order-fresh'))), lessThan(top(find.text('Сегодня').first)));
    expect(top(find.text('Сегодня').first), lessThan(top(find.byKey(const Key('order-free')))));
    expect(find.byKey(const Key('orders-notifications')), findsOneWidget);
  });

  testWidgets('queue decisions and assignment use the current server order', (t) async {
    final api = FakeApi([order(OrderStatus.pending)]);
    await pump(t, api);

    // The list only opens an order: it offers no decision of its own.
    expect(find.byType(FilledButton), findsNothing);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('incoming-decline')));
    await t.tap(find.byKey(const Key('incoming-decline')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    await t.tap(find.byKey(const Key('decline-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-accept')));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('confirm:')), ['confirm:o1']);
    // Accepting returns to the list, where the order now waits for a specialist.
    expect(find.text('Без мастера'), findsOneWidget);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();

    await t.ensureVisible(find.byKey(const Key('action-assign')));
    await t.tap(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    expect(
      t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed,
      isNotNull,
    ); // first free candidate preselected (ref 21)
    await t.tap(find.byKey(const Key('pick-sp2')));
    await t.pumpAndSettle();
    expect(api.calls, containsAll(<String>['specialistSchedule:sp1', 'specialistSchedule:sp2']));
    expect(api.calls.where((c) => c == 'assign:o1:sp2'), isEmpty);
    expect(find.text('Аккаунт не привязан'), findsOneWidget);
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('assign:o1:sp2'));
    expect(api.calls.indexOf('assign:o1:sp2'), greaterThan(api.calls.indexOf('specialistSchedule:sp2')));
    expect(find.text('Мастер назначен'), findsOneWidget);
  });

  testWidgets('search keeps the focus when nothing matches', (t) async {
    await pump(t, FakeApi([order(OrderStatus.pending)]));
    await t.tap(find.byKey(const Key('orders-search')));
    await t.pump();
    final focus = FocusManager.instance.primaryFocus;
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'zzz'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-no-results')), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, same(focus));
  });

  testWidgets('empty, error with retry and not-a-partner states are explicit', (t) async {
    final api = FakeApi([]);
    await pump(t, api);
    expect(find.byKey(const Key('queue-empty')), findsOneWidget);
    final bad = FakeApi([])..listError = const OrdersApiException(502, 'http_502');
    await pump(t, bad);
    expect(find.byKey(const Key('queue-error')), findsOneWidget);
    bad
      ..listError = null
      ..orders = [order(OrderStatus.pending)];
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-o1')), findsOneWidget);
    final nobody = FakeApi([])..listError = const OrdersApiException(403, 'not_a_partner');
    await pump(t, nobody);
    expect(find.byKey(const Key('not-linked')), findsOneWidget);
  });

  testWidgets('pending: confirm shows the server status, then assign picks a specialist', (t) async {
    final api = FakeApi([order(OrderStatus.pending)]);
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map'))); // pending opens the incoming screen; details behind its map button
    await t.pumpAndSettle();
    expect(find.byKey(const Key('action-assign')), findsNothing); // cannot assign before confirming
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('confirm-sheet-title')), findsOneWidget);
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pumpAndSettle();
    // Ref 20: a successful confirm lands on the accepted screen first.
    expect(find.byKey(const Key('accepted-title')), findsOneWidget);
    expect(find.text('Заказ принят'), findsOneWidget);
    expect(find.byKey(const Key('accepted-to-order')), findsOneWidget);
    await t.tap(find.byKey(const Key('accepted-assign')));
    await t.pumpAndSettle();
    // The picker covers the order screen, so status assertions run after it closes.
    expect(find.text('Аккаунт не привязан'), findsOneWidget); // unlinked specialist is visibly marked
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('photos-o1')), 120);
    await t.pumpAndSettle();
    // History + stepper timeline load on open and reload after confirm (the
    // post-confirm events reload races the picker schedule loads, so only the
    // causal order is pinned: confirm before assign, schedules before assign).
    // At least the open load and the reload after confirm; the exact count also depends on how many
    // times the lazy ListView rebuilds the history section while the test scrolls to the photos.
    expect(api.calls.where((c) => c == 'events:o1').length, greaterThanOrEqualTo(2));
    expect(api.calls.where((c) => c == 'confirm:o1'), hasLength(1));
    expect(
      api.calls,
      containsAll(<String>['specialistSchedule:sp1', 'specialistSchedule:sp2', 'assign:o1:sp1', 'estimates:o1', 'photos:o1']),
    );
    expect(api.calls.indexOf('confirm:o1'), lessThan(api.calls.indexOf('assign:o1:sp1')));
    expect(api.calls.indexOf('specialistSchedule:sp1'), lessThan(api.calls.indexOf('assign:o1:sp1')));
    expect(api.calls.indexOf('assign:o1:sp1'), lessThan(api.calls.indexOf('photos:o1')));
    await t.scrollUntilVisible(find.byKey(const Key('order-status')), -200);
    expect(find.text('Мастер назначен'), findsOneWidget);
    expect(find.byKey(const Key('order-specialist')), findsOneWidget);
    expect(find.text('Заменить мастера'), findsOneWidget);
  });

  testWidgets('specialist busy: the message is shown and the status is unchanged', (t) async {
    final api = FakeApi([order(OrderStatus.confirmed)])..assignError = const OrdersApiException(409, 'specialist_busy');
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('order-message')), 120);
    expect(find.text('Мастер занят в это время. Выберите другого.'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('order-status')), -200);
    expect(find.text('Подтверждена'), findsOneWidget);
  });

  testWidgets('decline and cancel ask for confirmation first', (t) async {
    final api = FakeApi([
      order(OrderStatus.pending),
      order(OrderStatus.assigned, id: 'o2', sp: 'sp1', slot: DateTime(2026, 12, 9, 10)),
    ]);
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-decline')));
    await t.pumpAndSettle();
    expect(api.calls, [
      'events:o1',
    ]); // only the history + stepper timeline loads; decline is not sent before confirmation
    expect(find.text('Отказ от заказа'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const Key('decline-confirm'))).onPressed,
      isNotNull,
    ); // first reason preselected (ref 23)
    await t.scrollUntilVisible(find.byKey(const Key('decline-reason-other')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-reason-other')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('decline-comment')), 100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, isNot(contains(startsWith('decline:')))); // «Другая причина» requires a comment
    expect(find.textContaining('Укажите комментарий'), findsOneWidget);
    await t.enterText(find.byKey(const Key('decline-comment')), 'Все заняты');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('decline:o1:other:Все заняты'));
    expect(find.text('Отклонён'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    await openCard(t, 'o2');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cancel-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Отменён'), findsOneWidget); // ref 30 pill
    expect(find.byKey(const Key('action-cancel')), findsNothing);
  });

  testWidgets('decline screen: no overflow at 320dp/200% in ru and kk, light and dark', (t) async {
    final pending = Order(
      id: 'o1',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: DateTime(2026, 12, 8, 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 'svc1',
      orderNumber: 'Z-100099',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    for (final lang in ['ru', 'kk']) {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        t.view.physicalSize = const Size(320, 640) * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: zangarLightTheme(),
            darkTheme: zangarDarkTheme(),
            themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
            locale: Locale(lang),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: DeclineOrderScreen(order: pending),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$lang $brightness');
        expect(find.byKey(const Key('decline-confirm')), findsOneWidget);
        expect(find.byKey(const Key('decline-cancel')), findsOneWidget);
      }
    }
  });

  testWidgets('a double tap sends the action once', (t) async {
    final api = FakeApi([order(OrderStatus.pending)])..gate = Completer();
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pump();
    await t.tap(find.byKey(const Key('action-confirm')), warnIfMissed: false);
    await t.pump();
    expect(api.calls, ['events:o1', 'confirm:o1']);
    api.gate!.complete();
    await t.pumpAndSettle();
  });

  testWidgets('stale order (changed elsewhere): reloads the truth and says so', (t) async {
    final api = FakeApi([order(OrderStatus.pending)])..stale = true;
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('order-message')), 200);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-message')), findsOneWidget);
    expect(find.text('Отменён'), findsOneWidget); // ref 30 pill
  });
}
