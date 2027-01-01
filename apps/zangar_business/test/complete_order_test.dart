import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/order_completion_api.dart';
import 'package:zangar_business/ui/complete_order_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/order_fixture.dart';

/// FakeApi plus the D6 completion calls; [allowed] stands for the `BOOKINGS_COMPLETE` permission.
class CompletingApi extends FakeApi implements OrderCompletionApi {
  CompletingApi(super.orders, {this.allowed = true});
  final bool allowed;
  Object? completeError;

  @override
  Future<bool> canComplete() async => allowed;

  @override
  Future<Order> complete(String id, String reason) async {
    calls.add('complete:$id:$reason');
    if (completeError != null) throw completeError!;
    final done = orders.firstWhere((o) => o.id == id);
    return Order(
      id: id, status: OrderStatus.completed, serviceTitle: done.serviceTitle, slot: done.slot, street: done.street,
      apartment: done.apartment, version: done.version + 1, serviceId: done.serviceId, orderNumber: done.orderNumber,
    );
  }
}

Future<void> _open(WidgetTester t, FakeApi api, Order order, {Locale locale = const Locale('ru'), ThemeMode mode = ThemeMode.light}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: businessLightTheme(),
    darkTheme: businessDarkTheme(),
    themeMode: mode,
    locale: locale,
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: OrderScreen(key: UniqueKey(), order: order, api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  Order inProgress() => namedOrder(OrderStatus.inProgress, 'ip1', 'Сантехник', number: 'HS-45829', priceType: 'fixed', priceFrom: 18000);

  testWidgets('entry button shows only with the permission and only while in progress', (t) async {
    await _open(t, CompletingApi([inProgress()], allowed: false), inProgress());
    expect(find.byKey(const Key('action-complete')), findsNothing);
    await _open(t, CompletingApi([namedOrder(OrderStatus.arrived, 'a1', 'Сантехник')]), namedOrder(OrderStatus.arrived, 'a1', 'Сантехник'));
    expect(find.byKey(const Key('action-complete')), findsNothing);
    await _open(t, FakeApi([inProgress()]), inProgress()); // an api without completion support
    expect(find.byKey(const Key('action-complete')), findsNothing);
    await _open(t, CompletingApi([inProgress()]), inProgress());
    expect(find.byKey(const Key('action-complete')), findsOneWidget);
  });

  testWidgets('full flow: reason and attestation are required, the server answer replaces the order', (t) async {
    final api = CompletingApi([inProgress()]);
    await _open(t, api, inProgress());
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('complete-screen')), findsOneWidget);
    expect(find.text('Проверьте результат'), findsWidgets);
    expect(find.byKey(const Key('complete-estimate')), findsOneWidget);
    // disabled until the attestation is ticked
    expect(t.widget<FilledButton>(find.byKey(const Key('complete-confirm'))).onPressed, isNull);
    await t.tap(find.byKey(const Key('complete-attest')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('complete-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Укажите причину завершения'), findsOneWidget); // empty reason refused locally
    expect(api.calls.where((c) => c.startsWith('complete:')), isEmpty);
    await t.enterText(find.byKey(const Key('complete-reason')), 'Мастер закончил');
    await t.tap(find.byKey(const Key('complete-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('complete:ip1:Мастер закончил'));
    expect(find.byKey(const Key('complete-screen')), findsNothing);
    expect(find.byKey(const Key('action-complete')), findsNothing); // completed: no more completion
  });

  testWidgets('cancel and back leave without a request; dirty form asks before leaving', (t) async {
    final api = CompletingApi([inProgress()]);
    await _open(t, api, inProgress());
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('complete-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('complete-screen')), findsNothing);
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('complete-reason')), 'x');
    await t.pump(); // the guard rebuilds before the next press, as it does for a real user
    await t.tap(find.byKey(const Key('complete-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('discard-stay')), findsOneWidget);
    await t.tap(find.byKey(const Key('discard-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('complete-screen')), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('complete:')), isEmpty);
  });

  testWidgets('a stale state (409) refreshes the order and shows the notice', (t) async {
    final api = CompletingApi([inProgress()])..completeError = const OrdersApiException(409, 'invalid_state');
    await _open(t, api, inProgress());
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('complete-attest')));
    await t.enterText(find.byKey(const Key('complete-reason')), 'ok');
    await t.tap(find.byKey(const Key('complete-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-message')), findsOneWidget);
  });

  testWidgets('a missing approved estimate (409 estimate_required) says what to do and keeps the order in progress', (t) async {
    final api = CompletingApi([inProgress()])..completeError = const OrdersApiException(409, 'estimate_required');
    await _open(t, api, inProgress());
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('complete-attest')));
    await t.enterText(find.byKey(const Key('complete-reason')), 'ok');
    await t.tap(find.byKey(const Key('complete-confirm')));
    await t.pumpAndSettle();
    expect(find.textContaining('должен одобрить смету'), findsOneWidget);
    expect(find.byKey(const Key('action-complete')), findsOneWidget);
  });

  for (final (locale, title, mode) in [
    (const Locale('kk'), 'Нәтижені тексеріңіз', ThemeMode.dark),
    (const Locale('en'), 'Check the result', ThemeMode.dark),
    (const Locale('ru'), 'Проверьте результат', ThemeMode.dark),
  ]) {
    testWidgets('screen renders in ${locale.languageCode} (${mode.name})', (t) async {
      await _open(t, CompletingApi([inProgress()]), inProgress(), locale: locale, mode: mode);
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('screen is the full-screen route (not a dialog)', (t) async {
    await _open(t, CompletingApi([inProgress()]), inProgress());
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    expect(find.byType(CompleteOrderScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });
}

