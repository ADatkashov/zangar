import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/analytics/analytics_sample.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/amount_format.dart';
import 'package:zangar_control/ui/analytics/analytics_finance_tab.dart';
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_control/ui/localization/events.dart';
import 'package:zangar_control/ui/localization/orders.dart';
import 'package:zangar_control/ui/localization/pay_loc.dart';
import 'package:zangar_control/ui/order_detail_screen.dart';
import 'package:zangar_control/ui/ops/payment_card.dart';
import 'package:zangar_control/ui/ops/payments_view.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ops_screens_test.dart' show FakeCases, FakeFinance, caseDetail, manualReturn;
import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart';
import 'ui_test.dart' show FakeApi;

const _paymentJson = {
  'intentId': 'p1',
  'orderId': 'o1',
  'orderNumber': 'Z-1',
  'serviceTitle': 'Смеситель',
  'partnerId': 'c1',
  'partnerName': 'Компания',
  'status': 'succeeded',
  'provider': 'direct',
  'amountTenge': 15000,
  'commissionTenge': 0,
  'refundedTenge': 0,
  'currency': 'KZT',
  'createdAt': '2026-12-23T10:00:00Z',
  'mode': 'direct',
  'method': 'card_pos',
  'confirmedByRole': 'specialist',
  'confirmedAt': '2026-12-23T11:00:00Z',
  'openReturns': 1,
};

const _returnJson = {
  'id': 'r1',
  'intentId': 'p1',
  'orderId': 'o1',
  'orderNumber': 'Z-1',
  'amountTenge': 4000,
  'reason': 'Скидка',
  'state': 'requested',
  'method': null,
  'requestedByRole': 'control',
  'createdAt': '2026-12-23T12:00:00Z',
  'sentAt': null,
  'closedAt': null,
  'closedByRole': null,
  'closeNote': null,
  'disputeId': 'd1',
};

const _detailJson = {
  'payment': _paymentJson,
  'clientSubject': 's',
  'partnerPayableTenge': 0,
  'platformCommissionTenge': 0,
  'refundableTenge': 11000,
  'settlement': <Object>[],
  'refunds': <Object>[],
  'timeline': [
    {'type': 'payment.confirmed', 'createdAt': '2026-12-23T11:00:00Z', 'amountTenge': 15000, 'reason': null, 'actorRole': 'specialist'},
  ],
  'returns': [_returnJson],
};

(HttpFinanceApi, List<http.Request>) _api(Object Function(http.Request) reply) {
  final log = <http.Request>[];
  return (
    HttpFinanceApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final r = build() as http.Request;
        log.add(r);
        return http.Response(jsonEncode(reply(r)), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      },
    ),
    log,
  );
}

FakeFinance _direct() => FakeFinance()..mode = 'direct';

Widget _app(Widget home, {ControlAccess? access, String lang = 'ru', ThemeMode theme = ThemeMode.light}) => MaterialApp(
  theme: zangarLightTheme(),
  darkTheme: zangarDarkTheme(),
  themeMode: theme,
  locale: Locale(lang),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => access == null ? child! : AccessScope(access: access, child: child!),
  home: home,
);

void _size(WidgetTester t, Size size) {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

Future<ControlAccess> _access(Set<String> permissions) async {
  final access = ControlAccess(admin: FakeAdmin()..perms = permissions);
  await access.load();
  return access;
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('wire contract', () {
    test('payments filter by mode and method and parse the direct row fields', () async {
      final (api, log) = _api(
        (_) => {
          'total': 1,
          'summary': {
            'payments': 1,
            'capturedTenge': 15000,
            'commissionTenge': 0,
            'refundedTenge': 0,
            'awaitingConfirmation': 3,
            'byStatus': <Object>[],
          },
          'items': [_paymentJson],
        },
      );
      final page = await api.payments(mode: 'direct', method: 'card_pos', status: 'processing');
      expect(log.single.url.path, '/api/v1/control/finance/payments');
      expect(log.single.url.queryParameters, containsPair('mode', 'direct'));
      expect(log.single.url.queryParameters, containsPair('method', 'card_pos'));
      expect(log.single.url.queryParameters, containsPair('status', 'processing'));
      expect(page.summary.awaitingConfirmation, 3);
      final p = page.items.single;
      expect((p.mode, p.method, p.confirmedByRole, p.openReturns), ('direct', 'card_pos', 'specialist', 1));
      expect(p.confirmedAt, DateTime.utc(2026, 12, 23, 11));
    });

    test('the card parses returns and actor roles; an older answer is read as online', () async {
      final (api, _) = _api((_) => _detailJson);
      final d = await api.payment('p1');
      expect(d.returns.single.state, 'requested');
      expect(d.returns.single.disputeId, 'd1');
      expect(d.timeline.single.actorRole, 'specialist');
      final old = parseFinancePayment({..._paymentJson}
        ..remove('mode')
        ..remove('method')
        ..remove('openReturns'));
      expect((old.mode, old.method, old.openReturns), ('online', null, 0));
    });

    test('mode, reconciliation and returns use their endpoints; closing a return posts the reason', () async {
      final (api, log) = _api((r) {
        final path = r.url.path;
        if (path.endsWith('/payment-mode')) {
          return {'mode': 'direct', 'provider': null, 'commissionBps': 0, 'onlineReady': false, 'blockers': ['provider_not_configured']};
        }
        if (path.endsWith('/reconciliation')) {
          return {
            'awaitingConfirmation': {'count': 2, 'amountTenge': 500, 'oldestAt': null},
            'unpaidCompleted': {'count': 4},
            'received': {'count': 9, 'amountTenge': 900, 'byBusiness': 6, 'bySpecialist': 3},
            'rejected': {'count': 1},
            'returnsRequested': {'count': 1, 'amountTenge': 10},
            'returnsSent': {'count': 2, 'amountTenge': 20},
          };
        }
        if (path.endsWith('/payment-returns')) return {'total': 1, 'items': [_returnJson]};
        return _detailJson;
      });
      expect((await api.paymentMode()).blockers, ['provider_not_configured']);
      final rec = await api.reconciliation();
      expect((rec.receivedByBusiness, rec.receivedBySpecialist, rec.returnsSentTenge), (6, 3, 20));
      expect((await api.paymentReturns(state: 'requested', limit: 10, offset: 20)).items.single.id, 'r1');
      expect(log.last.url.queryParameters, {'state': 'requested', 'limit': '10', 'offset': '20'});
      await api.confirmReturn('r1', reason: ' получено ');
      expect(log.last.method, 'POST');
      expect(log.last.url.path, '/api/v1/control/finance/payment-returns/r1/confirm');
      expect(jsonDecode(log.last.body), {'reason': 'получено'});
      await api.cancelReturn('r1', reason: 'ошибка');
      expect(log.last.url.path, '/api/v1/control/finance/payment-returns/r1/cancel');
    });

    test('a dispute decision reads the requested return and the payment mode', () async {
      final detail = {
        'id': 'd1',
        'bookingId': 'b1',
        'orderNumber': 'Z-1',
        'serviceTitle': 'x',
        'partnerName': 'y',
        'clientSubject': 's',
        'reason': 'price',
        'description': 'd',
        'status': 'resolved',
        'createdAt': '2026-12-23T10:00:00Z',
        'orderStatus': 'completed',
        'payment': {
          'intentId': 'p1',
          'status': 'succeeded',
          'amountTenge': 100,
          'refundedTenge': 0,
          'refundableTenge': 100,
          'currency': 'KZT',
          'mode': 'direct',
        },
        'messages': 0,
        'evidence': <Object>[],
        'clientDisputes': 1,
        'partnerDisputes': 1,
      };
      final api = HttpDisputeCasesApi(
        baseUrl: 'https://hs.test',
        send: (build) async => http.Response(
          jsonEncode({'dispute': detail, 'refundedTenge': 0, 'returnRequestedTenge': 40}),
          200,
        ),
      );
      final r = await api.decide('d1', idempotencyKey: 'k', outcome: 'resolved', resolution: 'вернуть', refundTenge: 40);
      expect((r.returnRequestedTenge, r.refundedTenge, r.dispute.payment!.mode), (40, 0, 'direct'));
    });
  });

  test('every booking event and pay key is labelled in all three languages', () {
    for (final event in [
      'payment_claimed',
      'payment_confirmed',
      'payment_rejected',
      'payment_return_requested',
      'payment_return_sent',
      'payment_return_rejected',
    ]) {
      for (final map in [eventsRu, eventsKk, eventsEn]) {
        expect(map['ev.$event'], isNotEmpty, reason: event);
      }
      for (final map in [ordersRu, ordersKk, ordersEn]) {
        expect(map['act_$event'], isNotEmpty, reason: event);
      }
    }
    expect(payKk.keys.toSet(), payRu.keys.toSet());
    expect(payEn.keys.toSet(), payRu.keys.toSet());
    // A confirmation is never worded as a verification.
    for (final v in payEn.values) {
      expect(v.toLowerCase(), isNot(contains('verified')));
    }
  });

  testWidgets('direct mode keeps the accruals tab of the frame, drops commission money and adds returns, reconciliation and mode', (t) async {
    _size(t, const Size(1425, 941));
    final api = _direct();
    await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api)));
    await t.pumpAndSettle();
    for (final key in ['fin-tab-refunds', 'kpi-fin-commission']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    for (final key in ['fin-tab-payouts', 'fin-tab-returns', 'fin-tab-reconciliation', 'fin-tab-mode', 'kpi-fin-awaiting']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('Подтверждён бизнесом'), findsNWidgets(2));
    expect(find.textContaining('Kaspi QR'), findsNWidgets(2)); // part of the row's second line

    await _tap(t, 'fin-mode-menu');
    await _tap(t, 'fin-mode-direct');
    await _tap(t, 'fin-method-menu');
    await _tap(t, 'fin-method-cash');
    expect(api.filters.last, ('direct', 'cash'));

    await _tap(t, 'fin-export');
    expect(find.byKey(const Key('export-payments')), findsOneWidget);
    expect(find.byKey(const Key('export-payouts')), findsNothing);
  });

  testWidgets('online mode keeps accruals and commission', (t) async {
    _size(t, const Size(1425, 941));
    await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: FakeFinance())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fin-tab-payouts')), findsOneWidget);
    expect(find.byKey(const Key('fin-tab-refunds')), findsOneWidget);
    expect(find.byKey(const Key('kpi-fin-commission')), findsOneWidget);
  });

  testWidgets('the reconciliation opens the filtered payments and returns; the mode screen has no switch', (t) async {
    _size(t, const Size(1425, 941));
    final api = _direct()..returns = [manualReturn()];
    await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api)));
    await t.pumpAndSettle();
    await _tap(t, 'fin-tab-reconciliation');
    expect(find.text(formatTenge(42000)), findsOneWidget);
    await _tap(t, 'rec-awaiting-open');
    expect(find.byType(PaymentsView), findsOneWidget);
    expect(find.text('Статус: Ждёт подтверждения'), findsOneWidget);
    await _tap(t, 'fin-tab-reconciliation');
    await _tap(t, 'rec-returns-sent-open');
    expect(find.byKey(const Key('return-r1')), findsOneWidget);
    await _tap(t, 'fin-tab-mode');
    expect(find.byKey(const Key('pm-blocker-owner_approval_missing')), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('the direct card names who confirmed, never verifies, and requests a return without moving money', (t) async {
    _size(t, const Size(1425, 941));
    final api = _direct()..confirmedByRole = 'specialist';
    await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1')));
    await t.pumpAndSettle();
    expect(find.textContaining('Подтвердил специалист'), findsOneWidget);
    expect(find.textContaining('не банковская проверка'), findsOneWidget);
    expect(find.textContaining('Получение денег подтверждено · Бизнес'), findsOneWidget);
    expect(find.text('Начислено компании'), findsNothing);
    await _tap(t, 'pay-refund');
    expect(find.byKey(const Key('refund-direct-note')), findsOneWidget);
    await t.enterText(find.byKey(const Key('refund-amount')), '500');
    await t.enterText(find.byKey(const Key('refund-reason')), 'Переплата');
    await _tap(t, 'refund-submit');
    expect(api.refundCalls.single.$2, 500);
    expect(find.text('Запрос на возврат отправлен бизнесу'), findsOneWidget);
  });

  testWidgets('a sent return is closed and a requested one withdrawn, each with a reason', (t) async {
    _size(t, const Size(1425, 1600));
    final api = _direct()..returns = [manualReturn(), manualReturn(id: 'r2', state: 'requested')];
    await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('return-cancel-r1')), findsNothing);
    expect(find.byKey(const Key('return-close-r2')), findsNothing);
    await _tap(t, 'return-close-r1');
    await _tap(t, 'return-submit');
    expect(find.byKey(const Key('return-error')), findsOneWidget);
    expect(api.returnCalls, isEmpty);
    await t.enterText(find.byKey(const Key('return-reason')), 'Клиент подтвердил по телефону');
    await _tap(t, 'return-submit');
    await _tap(t, 'return-cancel-r2');
    await t.enterText(find.byKey(const Key('return-reason')), 'Создан по ошибке');
    await _tap(t, 'return-submit');
    expect([for (final c in api.returnCalls) (c.$1, c.$2)], [('r1', 'confirm'), ('r2', 'cancel')]);
    expect(find.byKey(const Key('return-close-r1')), findsNothing);
  });

  testWidgets('a rejected return offers both closing and withdrawing', (t) async {
    _size(t, const Size(1425, 1600));
    final api = _direct()..returns = [manualReturn(state: 'rejected')];
    await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('return-close-r1')), findsOneWidget);
    expect(find.byKey(const Key('return-cancel-r1')), findsOneWidget);
  });

  testWidgets('without FINANCE_WRITE there is nothing to press', (t) async {
    _size(t, const Size(1425, 1600));
    final api = _direct()..returns = [manualReturn(), manualReturn(id: 'r2', state: 'requested')];
    final access = await _access({'FINANCE_READ'});
    await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1'), access: access));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pay-returns')), findsOneWidget);
    for (final key in ['pay-refund', 'return-close-r1', 'return-cancel-r2']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
  });

  testWidgets('an unconfirmed direct payment cannot be asked back', (t) async {
    _size(t, const Size(1425, 941));
    final api = _direct()..paymentState = 'processing';
    await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pay-refund')), findsNothing);
    expect(find.text('Получение денег ещё не подтверждено'), findsOneWidget);
  });

  testWidgets('the order payment tab of a direct payment shows the confirmation, not a settlement', (t) async {
    _size(t, const Size(1425, 1200));
    final order = ControlOrder(
      id: 'o1',
      orderNumber: 'Z-100045',
      serviceTitle: 'Замена крана',
      partnerName: 'Мастерская',
      status: 'completed',
      slot: DateTime(2026, 12, 12, 10),
      street: 'ул. Абая, 1',
      apartment: '4',
      createdAt: DateTime(2026, 12, 11),
      paymentIntentId: 'p1',
    );
    await t.pumpWidget(_app(OrderDetailScreen(order: order, api: FakeOrders(), finance: _direct())));
    await t.pumpAndSettle();
    expect(find.text('Подтверждён бизнесом'), findsOneWidget); // overview fact
    await _tap(t, 'tab-payment');
    expect(find.byKey(const Key('pay-direct')), findsOneWidget);
    expect(find.byKey(const Key('pay-summary')), findsNothing);
    expect(find.byKey(const Key('pay-entries')), findsNothing);
  });

  testWidgets('a dispute decision on a direct payment asks the business to return money', (t) async {
    _size(t, const Size(1425, 1600));
    final cases = FakeCases()..current = caseDetail(mode: 'direct');
    await t.pumpWidget(
      _app(
        DisputeScreen(
          dispute: Dispute(
            id: 'd1',
            bookingId: 'b1',
            reason: 'quality',
            description: 'x',
            status: DisputeStatus.open,
            createdAt: DateTime(2026, 12, 12),
          ),
          api: FakeApi([]),
          cases: cases,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Прямая оплата бизнесу'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('decide-refund')));
    await t.enterText(find.byKey(const Key('decide-refund')), '700');
    await t.enterText(find.byKey(const Key('resolution')), 'Вернуть часть суммы');
    await _tap(t, 'decide');
    expect(find.textContaining('Деньги не двигаются'), findsOneWidget);
    await _tap(t, 'decide-confirm');
    expect(find.text('Бизнесу отправлен запрос на возврат: ${formatTenge(700)}'), findsOneWidget);
  });

  testWidgets('analytics finance hides commission and accruals in direct mode', (t) async {
    _size(t, const Size(1425, 941));
    await t.pumpWidget(
      _app(const Scaffold(body: SingleChildScrollView(child: AnalyticsFinanceTab(sample: AnalyticsSample(), direct: true)))),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kpi-ana-fin-paid')), findsOneWidget);
    expect(find.byKey(const Key('kpi-ana-fin-commission')), findsNothing);
    expect(find.byKey(const Key('kpi-ana-fin-net')), findsNothing);
  });

  for (final (lang, theme) in [('ru', ThemeMode.light), ('kk', ThemeMode.dark), ('en', ThemeMode.light)]) {
    testWidgets('direct finance fits a narrow phone with large text ($lang)', (t) async {
      _size(t, const Size(320, 700));
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final api = _direct()..returns = [manualReturn(), manualReturn(id: 'r2', state: 'rejected', disputeId: 'd1')];
      await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api), lang: lang, theme: theme));
      await t.pumpAndSettle();
      for (final tab in ['fin-tab-returns', 'fin-tab-reconciliation', 'fin-tab-mode']) {
        await _tap(t, tab);
        await t.drag(find.byType(Scrollable).last, const Offset(0, -600));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: tab);
      }
      await t.pumpWidget(_app(PaymentCardScreen(api: api, intentId: 'p1'), lang: lang, theme: theme));
      await t.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await t.drag(find.byKey(const Key('pay-card')), const Offset(0, -500));
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
    });
  }
}
