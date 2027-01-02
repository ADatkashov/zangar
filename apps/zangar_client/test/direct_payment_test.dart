import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/booking/scope.dart';
import 'package:zangar_client/legal/delete_account_screen.dart';
import 'package:zangar_client/orders/orders_widgets.dart' show GradientPill;
import 'package:zangar_client/payments/order_payment_entry.dart';
import 'package:zangar_client/payments/payment_config.dart';
import 'package:zangar_client/payments/payment_detail_screen.dart';
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/payments/payments_delegate.dart';
import 'package:zangar_client/payments/http_payments_api.dart';
import 'package:zangar_client/shell/notification_center.dart';
import 'package:zangar_client/ui/feedback_section.dart' show DisputeScreen;
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support/direct_payments_server.dart';
import 'support/fake_account.dart';

/// Direct Payment Mode (docs/payments/DIRECT_PAYMENT.md): wire contract and screens.
Future<void> _pump(WidgetTester t, Widget home, {String lang = 'ru', Size size = const Size(400, 900), double textScale = 1, bool dark = false}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(BookingScope(
    catalog: FakeBackend(),
    api: FakeBackend(),
    now: () => DateTime(2026, 12, 12),
    child: MaterialApp(
      theme: clientTheme(Brightness.light),
      darkTheme: clientTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  ));
  await t.pumpAndSettle();
}

Widget _screen(DirectPaymentsServer s) => PaymentScreen(api: s.backend, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _see(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  expect(f, findsWidgets);
}

class _PayingOrders extends FakeOrdersApi with PaymentsDelegate implements PaymentsApi {
  _PayingOrders(super.orders, this.server);
  final DirectPaymentsServer server;
  @override
  HttpPaymentsApi get paymentsHttp => server.backend.paymentsHttp;
}

void main() {
  group('wire contract', () {
    test('config and options are read; an unreadable config fails safe to direct', () async {
      final s = DirectPaymentsServer()
        ..mode = 'online'
        ..savedMethods = true;
      expect((await s.backend.paymentConfig()).savedCards, isTrue);
      s.configDown = true;
      final fallback = await loadPaymentConfig(s.backend);
      expect(fallback.online, isFalse);
      expect(fallback.savedCards, isFalse);
      final o = await s.backend.paymentOptions('o1');
      expect((o.amountTenge, o.payable, o.blockedReason), (15000, true, null));
      expect(o.methods.map((m) => m.kind), ['kaspi_qr', 'cash']);
      expect(s.calls.last, 'GET /me/orders/o1/payment-options');
    });

    test('choose, claim, cancel and the history detail use the contract paths, bodies and headers', () async {
      final s = DirectPaymentsServer();
      final p = await s.backend.chooseMethod('o1', 'kaspi_qr', 'key-1');
      expect((p.status, p.method, p.direct, p.commissionTenge), ('created', 'kaspi_qr', true, 0));
      expect(s.calls.last, 'POST /me/orders/o1/payment-intents');
      expect(s.bodies.last, {'method': 'kaspi_qr'});
      expect(s.idempotencyKeys, ['key-1']);
      expect((await s.backend.claim('i1')).status, 'processing');
      expect(s.calls.last, 'POST /me/payments/i1/claim');
      expect((await s.backend.cancel('i1')).status, 'cancelled');
      s
        ..payment = s.intent('succeeded')
        ..returns = [s.returnOf('sent')]
        ..history = [
          {'type': 'payment.confirmed', 'at': '2026-12-12T11:00:00+05:00', 'actorRole': 'business', 'amountTenge': 15000, 'reason': null}
        ];
      final d = await s.backend.paymentDetail('i1');
      expect((d.payment.confirmedByRole, d.returns.single.state, d.history.single.actorRole), ('business', 'sent', 'business'));
      await s.backend.rejectReturn('i1', 'r1', 'Не пришли');
      expect(s.calls.last, 'POST /me/payments/i1/returns/r1/reject');
      expect(s.bodies.last, {'reason': 'Не пришли'});
      await s.backend.confirmReturn('i1', 'r1');
      expect(s.calls.last, 'POST /me/payments/i1/returns/r1/confirm');
    });
  });

  group('direct payment screen', () {
    testWidgets('choose a method, report "I paid": awaiting confirmation, never paid', (t) async {
      final s = DirectPaymentsServer();
      await _pump(t, _screen(s));
      expect(find.byKey(const Key('pay-add-method')), findsNothing);
      expect(find.byKey(const Key('pay-confirm')), findsNothing);
      expect(find.text('Безопасная оплата'), findsNothing);
      await _see(t, find.text('Комиссия ZANGAR'));
      await _see(t, find.text(formatPrice(0)));
      // The frame draws no partner text before a method is chosen.
      expect(find.byKey(const Key('pay-instructions')), findsNothing);
      await _tap(t, find.byKey(const Key('pay-choose')));
      expect(s.payment!['method'], 'kaspi_qr');
      await _tap(t, find.byKey(const Key('pay-partner-instructions')));
      // Partner text is plain selectable text, never a link.
      expect(t.widget<SelectableText>(find.byKey(const Key('pay-instructions'))).data, contains('https://example.test/pay'));
      Navigator.of(t.element(find.byKey(const Key('pay-instructions')))).pop();
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('pay-claim')));
      await t.tap(find.text('Назад'));
      await t.pumpAndSettle();
      expect(s.calls.where((c) => c.contains('claim')), isEmpty);
      await _tap(t, find.byKey(const Key('pay-claim')));
      await t.tap(find.byKey(const Key('pay-claim-yes')));
      await t.pumpAndSettle();
      expect(s.calls.where((c) => c.contains('claim')), hasLength(1));
      expect(find.byKey(const Key('pay-success')), findsNothing);
      await _see(t, find.byKey(const Key('pay-awaiting')));
      await _see(t, find.text('Ожидает подтверждения бизнесом'));
      expect(find.text('Оплата успешна'), findsNothing);
      s.payment = s.intent('succeeded');
      await _tap(t, find.byKey(const Key('pay-refresh')));
      await _see(t, find.text('Оплата подтверждена бизнесом'));
      await _see(t, find.text('Это подтверждение партнёра, а не проверка банка.'));
      await _see(t, find.byKey(const Key('pay-receipt-note')));
    });

    testWidgets('rejection shows the reason; the client can report again or cancel', (t) async {
      final s = DirectPaymentsServer();
      s.payment = s.intent('created', extra: {'rejectionReason': 'Деньги не поступили'});
      await _pump(t, _screen(s));
      await _see(t, find.byKey(const Key('pay-rejected')));
      await _see(t, find.textContaining('Деньги не поступили'));
      await _tap(t, find.byKey(const Key('pay-claim')));
      await t.tap(find.byKey(const Key('pay-claim-yes')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pay-rejected')), findsNothing);
      await _see(t, find.byKey(const Key('pay-awaiting')));

      s.payment = s.intent('created');
      await t.pumpWidget(const SizedBox());
      await _pump(t, _screen(s));
      await _tap(t, find.byKey(const Key('pay-cancel')));
      expect(s.payment!['status'], 'cancelled');
      await _see(t, find.byKey(const Key('pay-choose')));
    });

    testWidgets('a failed request keeps the idempotency key; a refused method says so', (t) async {
      final s = DirectPaymentsServer()..failNext = (503, 'unavailable');
      await _pump(t, _screen(s));
      await _tap(t, find.byKey(const Key('pay-choose')));
      await _see(t, find.byKey(const Key('pay-action-error')));
      await _tap(t, find.byKey(const Key('pay-choose')));
      expect(s.idempotencyKeys, hasLength(1)); // the refused request never reached the handler
      s
        ..payment = null
        ..failNext = (409, 'payment_method_unavailable');
      await t.pumpWidget(const SizedBox());
      await _pump(t, _screen(s));
      await _tap(t, find.byKey(const Key('pay-choose')));
      await _see(t, find.text('Этот способ сейчас недоступен. Выберите другой.'));
    });

    testWidgets('a blocked order explains why and offers nothing to press', (t) async {
      for (final (reason, text) in [
        ('completion_not_confirmed', 'Сначала подтвердите выполнение работ в заказе.'),
        ('no_amount', 'Итоговая стоимость ещё не согласована.'),
        ('already_paid', 'Этот заказ уже оплачен.'),
      ]) {
        await t.pumpWidget(const SizedBox());
        await _pump(t, _screen(DirectPaymentsServer()..blockedReason = reason));
        await _see(t, find.text(text));
        expect(find.byKey(const Key('pay-choose')), findsNothing);
        expect(find.byKey(const Key('pay-claim')), findsNothing);
      }
    });

    testWidgets('unreadable config means direct; online config keeps the provider screen', (t) async {
      await _pump(t, _screen(DirectPaymentsServer()..configDown = true));
      await _see(t, find.byKey(const Key('pay-choose')));
      await t.pumpWidget(const SizedBox());
      await _pump(t, _screen(DirectPaymentsServer()..mode = 'online'));
      await _see(t, find.byKey(const Key('pay-add-method')));
      expect(find.byKey(const Key('pay-choose')), findsNothing);
    });

    testWidgets('an unfinished direct payment is finished directly after the switch to online', (t) async {
      final s = DirectPaymentsServer()..mode = 'online';
      s.payment = s.intent('processing');
      await _pump(t, _screen(s));
      await _see(t, find.byKey(const Key('pay-awaiting')));
    });

    testWidgets('dispute opens the order dispute with the price reason', (t) async {
      final s = DirectPaymentsServer();
      s.payment = s.intent('processing');
      await _pump(t, _screen(s));
      await _tap(t, find.byKey(const Key('pay-dispute')));
      expect(t.widget<DisputeScreen>(find.byType(DisputeScreen)).initialReason.name, 'price');
    });

    for (final (lang, dark) in [('kk', true), ('en', false), ('ru', true)]) {
      testWidgets('320 dp with large text does not overflow ($lang, dark: $dark)', (t) async {
        final s = DirectPaymentsServer();
        s.payment = s.intent('created', extra: {'rejectionReason': 'Деньги не поступили на счёт компании'});
        await _pump(t, _screen(s), lang: lang, dark: dark, size: const Size(320, 640), textScale: 2);
        await _see(t, find.byKey(const Key('pay-details')));
        expect(t.takeException(), isNull);
        for (final status in ['processing', 'succeeded']) {
          s.payment = s.intent(status, extra: {'openReturns': 1});
          await t.pumpWidget(const SizedBox());
          await _pump(t, _screen(s), lang: lang, dark: dark, size: const Size(320, 640), textScale: 2);
          await _see(t, find.byKey(const Key('pay-details')));
          expect(t.takeException(), isNull);
        }
        s.returns = [s.returnOf('sent')];
        await _tap(t, find.byKey(const Key('pay-details')));
        await _see(t, find.byKey(const Key('pay-dispute')));
        expect(t.takeException(), isNull);
      });
    }
  });

  testWidgets('the payment detail states a rejection above the payment, also at 320 dp and 200% text', (t) async {
    final s = DirectPaymentsServer();
    s.payment = s.intent('created', extra: {'rejectionReason': 'Деньги не поступили'});
    await _pump(t, PaymentDetailScreen(api: s.backend, intentId: 'i1'), size: const Size(320, 640), textScale: 2);
    final banner = find.byKey(const Key('payment-rejected-reason'));
    expect(find.descendant(of: banner, matching: find.text('Бизнес не подтвердил оплату')), findsOneWidget);
    expect(find.descendant(of: banner, matching: find.textContaining('Деньги не поступили')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('history and returns', () {
    DirectPaymentsServer paid() {
      final s = DirectPaymentsServer();
      s
        ..payment = s.intent('succeeded', extra: {'openReturns': 1})
        ..returns = [s.returnOf('sent')]
        ..history = [
          {'type': 'payment.claimed', 'at': '2026-12-12T10:05:00+05:00', 'actorRole': 'consumer', 'amountTenge': 15000, 'reason': null},
          {'type': 'payment.confirmed', 'at': '2026-12-12T11:00:00+05:00', 'actorRole': 'business', 'amountTenge': 15000, 'reason': null},
        ];
      return s;
    }

    testWidgets('row opens the detail with timeline; receipt of a return is confirmed', (t) async {
      final s = paid();
      await _pump(t, PaymentHistoryScreen(api: s.backend));
      expect(find.text('Оплата подтверждена'), findsOneWidget);
      expect(find.text('Возврат: нужно ваше подтверждение'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('payment-i1')));
      await t.pumpAndSettle();
      await _see(t, find.text('Бизнес подтвердил получение'));
      await t.scrollUntilVisible(find.byKey(const ValueKey('return-confirm-r1')), -200, scrollable: find.byType(Scrollable).first);
      await _tap(t, find.byKey(const ValueKey('return-confirm-r1')));
      await t.tap(find.byKey(const Key('return-confirm-yes')));
      await t.pumpAndSettle();
      expect(s.calls, contains('POST /me/payments/i1/returns/r1/confirm'));
      expect(find.byKey(const ValueKey('return-confirm-r1')), findsNothing);
      await _see(t, find.text('Получение подтверждено'));
    });

    testWidgets('an unfinished payment opens its payment screen from the history', (t) async {
      final s = DirectPaymentsServer();
      s.payment = s.intent('created');
      await _pump(t, PaymentHistoryScreen(api: s.backend, payScreen: (p) => paymentScreenFor(s.backend, p)));
      await t.tap(find.byKey(const ValueKey('payment-i1')));
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('payment-open')));
      await _see(t, find.byKey(const Key('pay-claim')));
    });

    testWidgets('"it did not arrive" requires a reason', (t) async {
      final s = paid();
      await _pump(t, PaymentHistoryScreen(api: s.backend));
      await t.tap(find.byKey(const ValueKey('payment-i1')));
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const ValueKey('return-reject-r1')));
      expect(t.widget<FilledButton>(find.byKey(const Key('return-reason-send'))).onPressed, isNull);
      await t.enterText(find.byKey(const Key('return-reason')), 'На карте пусто');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('return-reason-send')));
      await t.pumpAndSettle();
      expect(s.bodies, contains(equals({'reason': 'На карте пусто'})));
      await _see(t, find.text('Вы сообщили, что деньги не пришли'));
    });
  });

  group('inside the app', () {
    Future<void> openHistory(WidgetTester t, _PayingOrders orders) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: orders);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-card-o1');
      await pause(t);
    }

    testWidgets('order history: payment state on the button and every payment event labelled', (t) async {
      final s = DirectPaymentsServer();
      s.payment = s.intent('processing');
      final orders = _PayingOrders([
        completedOrder('o1')
          ..confirmed = true
          ..events.addAll(['payment_claimed', 'payment_rejected', 'payment_confirmed', 'payment_return_requested', 'payment_return_sent', 'payment_return_rejected']),
      ], s);
      await openHistory(t, orders);
      expect(t.widget<GradientPill>(find.byKey(const Key('history-pay'))).label, 'Оплата ждёт подтверждения');
      await tapKey(t, 'history-events');
      for (final label in [
        'Вы сообщили об оплате',
        'Бизнес не подтвердил оплату заказа',
        'Бизнес подтвердил оплату',
        'Запрошен возврат денег',
        'Бизнес сообщил о возврате',
        'Вы сообщили, что возврат не пришёл',
      ]) {
        await t.scrollUntilVisible(find.text(label), 200, scrollable: find.descendant(of: find.byKey(const Key('order-timeline')), matching: find.byType(Scrollable)).first);
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('notifications name the payment event', (t) async {
      final center = NotificationCenter(remote: _Feed());
      await center.load();
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, notifications: center);
      await tapKey(t, 'open-notifications');
      await pause(t);
      expect(find.textContaining('Бизнес подтвердил оплату'), findsOneWidget);
    });

    testWidgets('profile offers payment history, not saved cards', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      expect(find.descendant(of: find.byKey(const Key('menu-payments')), matching: find.text('История платежей')), findsOneWidget);
      expect(find.text('Способы оплаты'), findsNothing);
    });

    testWidgets('account deletion does not list saved cards in direct mode', (t) async {
      await _pump(t, DeleteAccountScreen(api: FakeAccount()));
      expect(find.byKey(const Key('delete-submit'), skipOffstage: false), findsOneWidget);
      expect(find.text('Сохранённые способы оплаты'), findsNothing);
    });
  });
}

class _Feed implements NotificationsApi {
  @override
  Future<NotificationFeed> notifications() async => NotificationFeed(unread: 1, items: [
        AppNotification(id: 1, bookingId: 'o1', serviceTitle: 'Электрик', status: AppNotification.parseStatus('completed'), at: DateTime(2026, 12, 7, 10), read: false, action: 'payment_confirmed', orderNumber: 'Z-1'),
      ]);

  @override
  Future<void> markNotificationsRead() async {}
}
