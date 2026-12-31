import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/payments/payment_models.dart';
import 'package:zangar_business/payments/payments_api.dart';
import 'package:zangar_business/ui/notifications_screen.dart';
import 'package:zangar_business/ui/order_presentation.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/payment_settings_screen.dart';
import 'package:zangar_business/ui/payments_screen.dart';
import 'package:zangar_business/ui/price_format.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart' show Feed, FeedItem;

import 'order_fixtures.dart' show FakeApi;
import 'support/order_fixture.dart';
import 'support/payments_server.dart';

class _PayingApi extends FakeApi implements PaymentsProvider {
  _PayingApi(super.orders, this.server);
  final PaymentsServer server;
  @override
  PaymentsApi get payments => server.api;
}

const _paymentEvents = ['payment_claimed', 'payment_confirmed', 'payment_rejected', 'payment_return_requested', 'payment_return_sent', 'payment_return_rejected'];

PartnerPermissions _role(String role) => PartnerPermissions(role, const {'BOOKINGS_READ', 'BOOKINGS_READ_ALL'});

Future<void> _pump(
  WidgetTester t,
  Widget home, {
  String role = 'OWNER',
  String lang = 'ru',
  Size size = const Size(400, 1600),
  double textScale = 1,
  ThemeMode mode = ThemeMode.light,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(MaterialApp(
    theme: businessLightTheme(),
    darkTheme: businessDarkTheme(),
    themeMode: mode,
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (_, child) => PartnerAccessScope(permissions: _role(role), child: child!),
    home: home,
  ));
  await t.pumpAndSettle();
}

Order _completed() => namedOrder(OrderStatus.completed, 'o1', 'Сантехник', number: 'HS-100');

Widget _order(PaymentsServer server) {
  final order = _completed();
  return OrderScreen(order: order, api: _PayingApi([order], server));
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('wire contract', () {
    test('paths, bodies and the idempotency header', () async {
      final server = PaymentsServer();
      final data = await server.api.orderPayment('o1');
      expect(data.payment!.awaitingConfirmation, isTrue);
      expect(data.amountTenge, 15000);
      expect(data.history.single.type, 'payment.claimed');
      await server.api.confirm('o1', amountTenge: 15000, method: 'cash');
      await server.api.reject('o1', ' no money ');
      await server.api.recordReturn('p1', amountTenge: 100, reason: 'r', method: 'cash', idempotencyKey: 'key-1');
      server.returns = [PaymentsServer.returnJson('requested')];
      await server.api.sendReturn('r1', 'remote');
      await server.api.saveMethods(const [PaymentMethodSetting(kind: 'cash', enabled: true, instructions: '  ')]);
      await server.api.setCollector('sp1', true);
      expect(server.writes, [
        'POST /api/v1/partner/orders/o1/payment/confirm',
        'POST /api/v1/partner/orders/o1/payment/reject',
        'POST /api/v1/partner/payments/p1/returns',
        'POST /api/v1/partner/payment-returns/r1/send',
        'PUT /api/v1/partner/payment-settings',
        'PUT /api/v1/partner/payment-settings/collectors/sp1',
      ]);
      expect(server.body(0), {'amountTenge': 15000, 'method': 'cash'});
      expect(server.body(1), {'reason': 'no money'});
      expect(server.body(2), {'amountTenge': 100, 'reason': 'r', 'method': 'cash'});
      expect(server.body(3), {'method': 'remote'});
      expect(server.body(4), {
        'methods': [
          {'kind': 'cash', 'enabled': true, 'instructions': null},
        ],
      });
      expect(server.body(5), {'canConfirm': true});
      expect(server.requests.where((r) => r.url.path.endsWith('/returns')).single.headers['Idempotency-Key'], 'key-1');
    });

    test('list query and problem codes', () async {
      final server = PaymentsServer();
      final page = await server.api.payments(status: 'processing', from: '2026-12-01', to: '2026-12-24', limit: 50, offset: 0);
      expect(page.awaitingConfirmation, 1);
      expect(page.items.single.serviceTitle, 'Сантехник');
      expect(server.requests.single.url.queryParameters, {'status': 'processing', 'from': '2026-12-01', 'to': '2026-12-24', 'limit': '50', 'offset': '0'});
      await server.api.payments();
      expect(server.requests.last.url.queryParameters.keys, unorderedEquals(['limit', 'offset']));
      server.failNext = 'amount_mismatch';
      await expectLater(server.api.confirm('o1', amountTenge: 1, method: 'cash'), throwsA(isA<OrdersApiException>().having((e) => e.code, 'code', 'amount_mismatch')));
    });
  });

  group('order payment', () {
    testWidgets('a promo discount is shown and the confirmed amount is the discounted one', (t) async {
      final server = PaymentsServer(amount: 13500)..discount = 1500;
      await _pump(t, _order(server));
      expect(find.byKey(const Key('pay-discount')), findsOneWidget);
      expect(find.text('Скидка по промокоду SALE10'), findsOneWidget);
      expect(find.text(formatPrice(15000)), findsWidgets);
      await _tap(t, 'pay-confirm');
      expect(find.descendant(of: find.byKey(const Key('pay-confirm-sheet')), matching: find.textContaining(formatPrice(13500))), findsOneWidget);
    });

    testWidgets('confirm needs the sheet with amount and method, then shows "confirmed by the business"', (t) async {
      final server = PaymentsServer();
      await _pump(t, _order(server));
      expect(find.text('Ожидает подтверждения'), findsOneWidget);
      expect(find.text('0% · 0 ₸'), findsOneWidget);
      await _tap(t, 'pay-confirm');
      final sheet = find.byKey(const Key('pay-confirm-sheet'));
      expect(find.descendant(of: sheet, matching: find.textContaining(formatPrice(15000))), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Kaspi QR')), findsWidgets);
      expect(server.writes, isEmpty);
      await _tap(t, 'pay-sheet-cancel');
      expect(server.writes, isEmpty);
      await _tap(t, 'pay-confirm');
      await _tap(t, 'pay-method-cash');
      await _tap(t, 'pay-confirm-submit');
      expect(server.body(0), {'amountTenge': 15000, 'method': 'cash'});
      expect(find.text('Получено'), findsOneWidget);
      expect(find.text('Подтверждено компанией'), findsOneWidget);
      expect(find.textContaining('не проверка банком'), findsOneWidget);
      expect(find.byKey(const Key('pay-confirm')), findsNothing);
      expect(find.byKey(const Key('pay-reject')), findsNothing);
    });

    testWidgets('reject requires a reason and returns the payment to awaiting', (t) async {
      final server = PaymentsServer();
      await _pump(t, _order(server));
      await _tap(t, 'pay-reject');
      await _tap(t, 'pay-reject-submit');
      expect(find.text('Укажите причину.'), findsOneWidget);
      expect(server.writes, isEmpty);
      await t.enterText(find.byKey(const Key('pay-reject-reason')), 'Деньги не поступили');
      await _tap(t, 'pay-reject-submit');
      expect(server.body(0), {'reason': 'Деньги не поступили'});
      expect(find.text('Ожидает оплаты'), findsOneWidget);
      expect(find.text('Деньги не поступили'), findsOneWidget);
      // Cash handed over: the business may still confirm, but there is no claim to reject.
      expect(find.byKey(const Key('pay-confirm')), findsOneWidget);
      expect(find.byKey(const Key('pay-reject')), findsNothing);
    });

    testWidgets('amount mismatch re-reads the server and says so', (t) async {
      final server = PaymentsServer()..failNext = 'amount_mismatch';
      await _pump(t, _order(server));
      await _tap(t, 'pay-confirm');
      server.amount = 17000;
      await _tap(t, 'pay-confirm-submit');
      expect(find.textContaining('Сумма изменилась'), findsOneWidget);
      expect(find.text(formatPrice(17000)), findsWidgets);
      expect(find.text('Ожидает подтверждения'), findsOneWidget);
    });

    testWidgets('after a cancelled attempt the server may allow confirming its current amount', (t) async {
      final server = PaymentsServer(status: 'cancelled')..orderAmount = 18000;
      await _pump(t, _order(server));
      await _tap(t, 'pay-confirm');
      await _tap(t, 'pay-confirm-submit');
      expect(server.body(0), {'amountTenge': 18000, 'method': 'kaspi_qr'});
    });

    testWidgets('STAFF and VIEWER get no payment card and no payment request (no FINANCE_READ)', (t) async {
      for (final role in ['STAFF', 'VIEWER']) {
        final server = PaymentsServer();
        await _pump(t, KeyedSubtree(key: UniqueKey(), child: _order(server)), role: role);
        expect(find.byKey(const Key('order-payment')), findsNothing);
        expect(server.requests, isEmpty);
      }
    });

    testWidgets('a 403 from the server leaves no broken card', (t) async {
      final server = PaymentsServer()..forbidden = true;
      await _pump(t, _order(server), role: 'MANAGER');
      expect(find.byKey(const Key('order-payment')), findsNothing);
      expect(find.byKey(const Key('pay-load-failed')), findsNothing);
      await _pump(t, KeyedSubtree(key: UniqueKey(), child: PaymentsScreen(api: server.api)), role: 'MANAGER');
      expect(find.text('Ваша роль не позволяет это действие.'), findsOneWidget);
    });

    testWidgets('canConfirm=false from the server hides the actions; MANAGER with it sees them', (t) async {
      await _pump(t, _order(PaymentsServer(canConfirm: false)), role: 'MANAGER');
      expect(find.byKey(const Key('pay-confirm')), findsNothing);
      await _pump(t, KeyedSubtree(key: UniqueKey(), child: _order(PaymentsServer())), role: 'MANAGER');
      expect(find.byKey(const Key('pay-confirm')), findsOneWidget);
    });

    testWidgets('manual return: amount is capped, a retry reuses the idempotency key', (t) async {
      final server = PaymentsServer(status: 'succeeded')..failNext = 'http_500';
      server.failStatus = 500;
      await _pump(t, _order(server));
      Future<void> submit() async {
        await _tap(t, 'pay-return-record');
        await t.enterText(find.byKey(const Key('pay-return-amount')), '4000');
        await t.enterText(find.byKey(const Key('pay-return-reason')), 'Скидка');
        await _tap(t, 'pay-method-cash');
        await _tap(t, 'pay-return-submit');
      }

      await _tap(t, 'pay-return-record');
      await t.enterText(find.byKey(const Key('pay-return-amount')), '99999');
      await t.enterText(find.byKey(const Key('pay-return-reason')), 'x');
      await _tap(t, 'pay-method-cash');
      await _tap(t, 'pay-return-submit');
      expect(find.text('От 1 до 15000 ₸'), findsOneWidget);
      expect(server.writes, isEmpty);
      await _tap(t, 'pay-sheet-cancel');

      await submit();
      expect(find.byKey(const Key('pay-message')), findsOneWidget);
      await submit();
      final keys = [for (final r in server.requests) if (r.method == 'POST') r.headers['Idempotency-Key']];
      expect(keys, hasLength(2));
      expect(keys.first, keys.last);
      expect(keys.first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      expect(find.byKey(const Key('pay-return-r2')), findsOneWidget);
      expect(find.text('Отправлен, ждём клиента'), findsOneWidget);
    });

    testWidgets('a requested return can be marked as sent', (t) async {
      final server = PaymentsServer(status: 'succeeded')..returns = [PaymentsServer.returnJson('requested')];
      await _pump(t, _order(server));
      await _tap(t, 'pay-return-send-r1');
      await _tap(t, 'pay-method-remote');
      await _tap(t, 'pay-send-submit');
      expect(server.body(0), {'method': 'remote'});
      expect(find.byKey(const Key('pay-return-send-r1')), findsNothing);
      expect(find.text('Отправлен, ждём клиента'), findsOneWidget);
    });

    testWidgets('an unknown status is named as unknown, never guessed', (t) async {
      final order = _completed();
      final server = PaymentsServer();
      await _pump(t, OrderScreen(order: order, api: _PayingApi([order], server..status = 'bad')));
      expect(find.text('Статус уточняется'), findsOneWidget);
      expect(find.byKey(const Key('pay-confirm')), findsNothing);
    });
  });

  group('history and settings', () {
    testWidgets('totals, commission 0%, status filter and opening a payment', (t) async {
      final server = PaymentsServer();
      await _pump(t, PaymentsScreen(api: server.api));
      expect(find.text('0%'), findsOneWidget);
      // The claim to check leads the screen and is listed once.
      expect(find.byKey(const Key('pay-awaiting')), findsOneWidget);
      expect(find.byKey(const Key('pay-item-p1')), findsOneWidget);
      for (final word in ['К выплате', 'Переведено', 'Задолженность']) {
        expect(find.textContaining(word), findsNothing);
      }
      await _tap(t, 'pay-filter-succeeded');
      expect(find.byKey(const Key('pay-empty')), findsOneWidget);
      await _tap(t, 'pay-filter-processing');
      expect(server.requests.last.url.queryParameters['status'], 'processing');
      await _tap(t, 'pay-item-p1');
      expect(find.byKey(const Key('pay-confirm')), findsOneWidget);
    });

    testWidgets('online mode keeps the settlement report', (t) async {
      final server = PaymentsServer(mode: 'online');
      await _pump(t, PaymentsScreen(api: server.api, onlineBuilder: (_) => const Scaffold(body: Text('settlements'))));
      expect(find.text('settlements'), findsOneWidget);
      expect(server.writes, isEmpty);
    });

    testWidgets('OWNER saves methods, keeps at least one and grants a specialist', (t) async {
      final server = PaymentsServer();
      await _pump(t, PaymentSettingsScreen(api: server.api), size: const Size(400, 2400));
      await _tap(t, 'pay-enable-kaspi_qr');
      await _tap(t, 'pay-enable-cash');
      await _tap(t, 'pay-save');
      expect(find.text('Оставьте хотя бы один способ.'), findsOneWidget);
      expect(server.writes, isEmpty);
      await _tap(t, 'pay-enable-card_pos');
      await t.enterText(find.byKey(const Key('pay-instructions-card_pos')), 'Терминал у мастера');
      await _tap(t, 'pay-save');
      final sent = (server.body(0)['methods'] as List).cast<Map<String, dynamic>>();
      expect(sent, hasLength(5));
      expect([for (final m in sent) if (m['enabled'] == true) m['kind']], ['card_pos']);
      expect(sent.firstWhere((m) => m['kind'] == 'card_pos')['instructions'], 'Терминал у мастера');
      await _tap(t, 'pay-collector-sp1');
      expect(server.collector, isTrue);
    });

    testWidgets('MANAGER reads the settings only', (t) async {
      final server = PaymentsServer()..canEdit = false;
      await _pump(t, PaymentSettingsScreen(api: server.api), role: 'MANAGER', size: const Size(400, 2400));
      expect(find.byKey(const Key('pay-save')), findsNothing);
      expect(t.widget<SwitchListTile>(find.byKey(const Key('pay-enable-cash'))).onChanged, isNull);
      expect(t.widget<SwitchListTile>(find.byKey(const Key('pay-collector-sp1'))).onChanged, isNull);
    });
  });

  group('events and layout', () {
    test('payment events have their own labels in RU, KK and EN', () {
      for (final lang in ['ru', 'kk', 'en']) {
        final s = Strings(lang);
        for (final action in _paymentEvents) {
          expect(eventActionLabel(s, action), isNot(s['ntf_generic']), reason: '$lang $action');
        }
      }
    });

    testWidgets('notifications name a payment event', (t) async {
      final api = FakeApi([_completed()])
        ..feedData = Feed(unread: 1, items: [
          FeedItem(id: 1, bookingId: 'o1', action: 'payment_claimed', status: 'completed', serviceTitle: 'Сантехник', orderNumber: 'HS-100', at: DateTime(2026, 12, 20, 10), read: false),
        ]);
      await _pump(t, NotificationsScreen(api: api));
      expect(find.text('Клиент сообщил об оплате'), findsOneWidget);
      expect(find.text('№HS-100 · Сантехник · 10:00'), findsOneWidget);
    });

    for (final lang in ['ru', 'kk', 'en']) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('$lang ${mode.name}: no overflow at 320dp and 200% text', (t) async {
          final server = PaymentsServer()..returns = [PaymentsServer.returnJson('requested')];
          const size = Size(320, 568);
          Future<void> check(Widget w) async {
            await _pump(t, KeyedSubtree(key: UniqueKey(), child: w), lang: lang, mode: mode, size: size, textScale: 2);
            expect(t.takeException(), isNull);
            for (var i = 0; i < 6; i++) {
              await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
              await t.pumpAndSettle();
              expect(t.takeException(), isNull);
            }
          }

          await check(PaymentsScreen(api: server.api));
          await check(PaymentSettingsScreen(api: server.api));
          await check(PaymentOrderScreen(api: server.api, orderId: 'o1', orderNumber: 'HS-100', serviceTitle: 'Сантехник'));
          await check(PaymentOrderScreen(api: server.api, orderId: 'o1', orderNumber: 'HS-100', serviceTitle: 'Сантехник'));
          await _pump(t, KeyedSubtree(key: UniqueKey(), child: PaymentOrderScreen(api: server.api, orderId: 'o1', orderNumber: 'HS-100', serviceTitle: 'x')), lang: lang, mode: mode, size: size, textScale: 2);
          await _tap(t, 'pay-confirm');
          expect(t.takeException(), isNull);
          await _tap(t, 'pay-sheet-cancel');
          await _tap(t, 'pay-reject');
          expect(t.takeException(), isNull);
          await _tap(t, 'pay-sheet-cancel');
          await _tap(t, 'pay-return-send-r1');
          expect(t.takeException(), isNull);
          await _tap(t, 'pay-sheet-cancel');
          server.status = 'succeeded';
          await _tap(t, 'pay-refresh');
          await _tap(t, 'pay-return-record');
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
