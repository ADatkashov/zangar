import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'ui_test.dart' show FakeApi;

final _at = DateTime.utc(2026, 12, 12, 9, 1);

FinancePayment row({
  String id = 'p1',
  int refunded = 0,
  String status = 'succeeded',
  String mode = 'online',
  String? method,
  String? confirmedByRole,
  int openReturns = 0,
}) => (
  intentId: id,
  orderId: 'o1',
  orderNumber: 'Z-100045',
  serviceTitle: 'Замена крана',
  partnerId: 'c1',
  partnerName: 'Мастерская «Дом в порядке»',
  status: status,
  provider: 'mock',
  amountTenge: 2500,
  commissionTenge: 250,
  refundedTenge: refunded,
  currency: 'KZT',
  createdAt: _at,
  mode: mode,
  method: method,
  confirmedByRole: confirmedByRole,
  confirmedAt: confirmedByRole == null ? null : _at,
  openReturns: openReturns,
);

PaymentReturn manualReturn({String id = 'r1', String state = 'sent', String? disputeId}) => (
  id: id,
  intentId: 'p1',
  orderId: 'o1',
  orderNumber: 'Z-100045',
  amountTenge: 500,
  reason: 'Работа выполнена не полностью',
  state: state,
  method: state == 'requested' ? null : 'cash',
  requestedByRole: 'control',
  createdAt: _at,
  sentAt: state == 'sent' ? _at : null,
  closedAt: null,
  closedByRole: null,
  closeNote: null,
  disputeId: disputeId,
);

class FakeFinance implements FinanceApi {
  final queries = <(String?, String, int)>[];
  final refundCalls = <(String, int?, String)>[];
  final exports = <String>[];
  Object? refundError;
  Object? listError;
  int refunded = 0;
  int count = 2;

  /// `direct` turns the platform and its payments into direct mode.
  String mode = 'online';
  Object? modeError;
  String paymentState = 'succeeded';
  String? confirmedByRole;
  List<PaymentReturn> returns = [];
  final returnCalls = <(String, String, String)>[];
  final filters = <(String?, String?)>[];
  Object? returnError;

  bool get _direct => mode == 'direct';

  FinancePayment _row(String id) => row(
    id: id,
    refunded: refunded,
    status: paymentState != 'succeeded' ? paymentState : (refunded == 0 ? 'succeeded' : 'partially_refunded'),
    mode: mode,
    method: _direct ? 'kaspi_qr' : null,
    confirmedByRole: confirmedByRole ?? (_direct && paymentState == 'succeeded' ? 'business' : null),
    openReturns: returns.where((r) => r.state != 'confirmed' && r.state != 'cancelled').length,
  );

  FinancePaymentDetail _detail(String id) => (
    payment: _row(id),
    clientSubject: 'opaque-subject',
    partnerPayableTenge: 2250,
    platformCommissionTenge: 250,
    refundableTenge: 2500 - refunded,
    settlement: [(kind: 'partner_payable', amountTenge: 2250, createdAt: _at)],
    refunds: const [],
    timeline: [
      (
        type: 'payment.created',
        createdAt: _at,
        amountTenge: null,
        reason: null,
        actorRole: _direct ? 'consumer' : null,
      ),
      (
        type: _direct ? 'payment.confirmed' : 'payment.succeeded',
        createdAt: _at,
        amountTenge: null,
        reason: null,
        actorRole: _direct ? 'business' : null,
      ),
    ],
    returns: returns,
  );

  @override
  Future<FinancePaymentPage> payments({
    String? status,
    String? provider,
    String? partnerId,
    String? mode,
    String? method,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async {
    if (listError != null) throw listError!;
    filters.add((mode, method));
    queries.add((status, q, offset));
    final items = [
      for (var i = offset; i < count && i < offset + limit; i++)
        _row('p${i + 1}'),
    ];
    return (
      total: count,
      summary: (
        payments: count,
        capturedTenge: 2500 * count,
        commissionTenge: 250 * count,
        refundedTenge: refunded,
        byStatus: {'succeeded': count},
        awaitingConfirmation: _direct ? 1 : 0,
      ),
      items: items,
    );
  }

  @override
  Future<FinancePaymentDetail> payment(String id) async => _detail(id);

  @override
  Future<PaymentModeInfo> paymentMode() async {
    if (modeError != null) throw modeError!;
    return (
      mode: mode,
      provider: _direct ? null : 'mock',
      commissionBps: _direct ? 0 : 1000,
      onlineReady: false,
      blockers: ['provider_is_test', 'owner_approval_missing'],
    );
  }

  @override
  Future<Reconciliation> reconciliation() async => (
    awaitingCount: 1,
    awaitingTenge: 2500,
    awaitingOldestAt: _at,
    unpaidCompleted: 2,
    receivedCount: 7,
    receivedTenge: 42000,
    receivedByBusiness: 5,
    receivedBySpecialist: 2,
    rejectedCount: 1,
    returnsRequestedCount: 1,
    returnsRequestedTenge: 500,
    returnsSentCount: 1,
    returnsSentTenge: 700,
  );

  @override
  Future<PaymentReturnPage> paymentReturns({String? state, int limit = 20, int offset = 0}) async {
    final items = [for (final r in returns) if (state == null || r.state == state) r];
    return (total: items.length, items: items);
  }

  Future<FinancePaymentDetail> _close(String id, String action, String reason) async {
    returnCalls.add((id, action, reason));
    if (returnError != null) throw returnError!;
    final state = action == 'confirm' ? 'confirmed' : 'cancelled';
    returns = [for (final r in returns) r.id == id ? manualReturn(id: id, state: state) : r];
    return _detail('p1');
  }

  @override
  Future<FinancePaymentDetail> confirmReturn(String returnId, {required String reason}) =>
      _close(returnId, 'confirm', reason);

  @override
  Future<FinancePaymentDetail> cancelReturn(String returnId, {required String reason}) =>
      _close(returnId, 'cancel', reason);

  @override
  Future<FinancePaymentDetail> refund(
    String intentId, {
    required String idempotencyKey,
    required String reason,
    int? amountTenge,
  }) async {
    refundCalls.add((idempotencyKey, amountTenge, reason));
    if (refundError != null) throw refundError!;
    refunded += amountTenge!;
    return _detail(intentId);
  }

  @override
  Future<FinanceRefundPage> refunds({
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async => (
    total: 1,
    refundedTenge: 500,
    items: [
      (
        eventId: 'e1',
        intentId: 'p1',
        orderNumber: 'Z-100045',
        serviceTitle: 'Замена крана',
        partnerName: 'Мастерская',
        amountTenge: 500,
        actorName: 'Оператор',
        reason: 'Не выполнено',
        createdAt: _at,
      ),
    ],
  );

  static const _partner = (
    partnerId: 'c1',
    partnerName: 'Мастерская «Дом в порядке»',
    payableTenge: 4500,
    clawbackTenge: 500,
    netTenge: 4000,
    legs: 3,
    lastAt: null,
  );

  @override
  Future<FinancePayoutPage> payouts({
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async => (
    total: 1,
    payableTenge: 4500,
    clawbackTenge: 500,
    netTenge: 4000,
    items: [_partner],
  );

  @override
  Future<FinancePayoutDetail> payout(
    String partnerId, {
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async => (
    partner: _partner,
    legsTotal: 1,
    legs: [
      (
        id: 'l1',
        kind: 'partner_clawback',
        amountTenge: 500,
        createdAt: _at,
        orderNumber: 'Z-100041',
      ),
    ],
  );

  @override
  Future<FinanceExport> export(
    String kind, {
    DateTime? from,
    DateTime? to,
  }) async {
    exports.add(kind);
    return (
      filename: '$kind.csv',
      bytes: utf8.encode('\uFEFFa,b\r\n1,2'),
      rows: 1,
      truncated: true,
    );
  }
}

DisputeCaseDetail caseDetail({String status = 'open', String? resolution, String? mode}) => (
  id: 'd1',
  bookingId: 'b1',
  orderNumber: 'Z-100065',
  serviceTitle: 'Замена крана',
  partnerName: 'Мастерская «Дом в порядке»',
  specialistName: 'Нуржан',
  clientSubject: 'opaque-subject',
  reason: 'quality',
  description: 'После ремонта протекает кран.',
  status: status,
  resolution: resolution,
  resolvedByName: resolution == null ? null : 'Оператор',
  createdAt: _at,
  resolvedAt: resolution == null ? null : _at,
  orderStatus: 'completed',
  priceType: 'fixed',
  priceFrom: 2500,
  currency: 'KZT',
  slot: _at,
  payment: (
    intentId: 'p1',
    status: 'succeeded',
    amountTenge: 2500,
    refundedTenge: 0,
    refundableTenge: 2500,
    currency: 'KZT',
    mode: mode,
  ),
  messages: 1,
  evidence: [
    (
      photoId: 'f1',
      messageId: 'm1',
      authorRole: 'consumer',
      contentType: 'image/jpeg',
      sizeBytes: 2048,
      createdAt: _at,
    ),
  ],
  clientDisputes: 2,
  partnerDisputes: 5,
);

class FakeCases implements DisputeCasesApi {
  final queries = <(String?, String?, bool)>[];
  final decisions = <(String, String, int?)>[];
  Object? decideError;
  DisputeCaseDetail current = caseDetail();
  final exports = <(String?, String?, String)>[];

  @override
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to}) async {
    exports.add((status, reason, q));
    return 'id;status';
  }

  @override
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  }) async {
    queries.add((status, reason, oldestFirst));
    return (
      total: 1,
      counts: (open: 1, resolved: 13, rejected: 0, cancelled: 0),
      items: [
        (
          id: 'd1',
          bookingId: 'b1',
          orderNumber: 'Z-100065',
          serviceTitle: 'Замена крана',
          partnerName: 'Мастерская «Дом в порядке»',
          specialistName: 'Нуржан',
          reason: 'quality',
          status: 'open',
          descriptionPreview: 'После ремонта протекает кран.',
          createdAt: _at,
          resolvedAt: null,
          ageHours: 5,
          messages: 1,
          photos: 1,
          priceType: 'fixed',
          priceFrom: 24000,
          currency: 'KZT',
        ),
      ],
    );
  }

  @override
  Future<DisputeCaseDetail> detail(String id) async => current;

  @override
  Future<DisputeDecisionResult> decide(
    String id, {
    required String idempotencyKey,
    required String outcome,
    required String resolution,
    int? refundTenge,
  }) async {
    decisions.add((idempotencyKey, outcome, refundTenge));
    if (decideError != null) throw decideError!;
    final mode = current.payment?.mode;
    current = caseDetail(status: outcome, resolution: resolution, mode: mode);
    final direct = mode == 'direct';
    return (
      dispute: current,
      refundedTenge: direct ? 0 : refundTenge ?? 0,
      returnRequestedTenge: direct ? refundTenge ?? 0 : 0,
      replayed: false,
    );
  }
}

Widget _app(Widget home, {ControlAccess? access}) => MaterialApp(
  theme: zangarLightTheme(),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) =>
      access == null ? child! : AccessScope(access: access, child: child!),
  home: home,
);

Future<ControlAccess> _access(Set<String> permissions) async {
  final access = ControlAccess(admin: FakeAdmin()..perms = permissions);
  await access.load();
  return access;
}

void _phone(
  WidgetTester t, {
  Size size = const Size(400, 1400),
  String lang = 'ru',
}) {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('payments: server totals, status filter, search and pages', (
    t,
  ) async {
    _phone(t, size: const Size(400, 4000));
    final api = FakeFinance()..count = 25;
    await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kpi-fin-commission')), findsOneWidget);
    expect(find.text('Показано 1–20 из 25'), findsOneWidget);
    await _tap(t, 'ops-next');
    expect(api.queries.last, (null, '', 20));
    await _tap(t, 'fin-status-menu');
    await _tap(t, 'fin-status-refunded');
    expect(api.queries.last, ('refunded', '', 0));
    await t.enterText(find.byType(TextField).first, 'Z-1');
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    expect(api.queries.last, ('refunded', 'Z-1', 0));
    expect(t.takeException(), isNull);
  });

  testWidgets('payments: forbidden is said, not shown as an empty list', (
    t,
  ) async {
    _phone(t);
    await t.pumpWidget(
      _app(
        FinanceScreen(
          api: FakeOrders(),
          finance: FakeFinance()
            ..listError = const ControlApiException(403, 'forbidden'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ops-forbidden')), findsOneWidget);
  });

  testWidgets(
    'refund: reason required, unanswered retry reuses the key, then success',
    (t) async {
      _phone(t);
      final api = FakeFinance()..refundError = Exception('timeout');
      await t.pumpWidget(
        _app(
          FinanceScreen(api: FakeOrders(), finance: api),
          access: await _access({'FINANCE_WRITE'}),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, 'payment-p1');
      expect(find.text('opaque-subject'), findsNothing);
      await _tap(t, 'pay-refund');
      await _tap(t, 'refund-submit');
      expect(api.refundCalls, isEmpty, reason: 'no reason, no call');
      await t.enterText(find.byKey(const Key('refund-amount')), '500');
      await t.enterText(
        find.byKey(const Key('refund-reason')),
        'Работа не выполнена',
      );
      await _tap(t, 'refund-submit');
      expect(
        t.widget<TextField>(find.byKey(const Key('refund-amount'))).readOnly,
        isTrue,
      );
      api.refundError = null;
      await _tap(t, 'refund-submit');
      expect(api.refundCalls.length, 2);
      expect(api.refundCalls[0], api.refundCalls[1]);
      expect(find.byKey(const Key('refund-submit')), findsNothing);
      expect(find.textContaining('2\u00a0000\u00a0₸'), findsWidgets);
    },
  );

  testWidgets(
    'refund: a rejected request unlocks the form and gets a new key',
    (t) async {
      _phone(t);
      final api = FakeFinance()
        ..refundError = const ControlApiException(409, 'invalid_state');
      await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api)));
      await t.pumpAndSettle();
      await _tap(t, 'payment-p1');
      await _tap(t, 'pay-refund');
      await t.enterText(find.byKey(const Key('refund-reason')), 'Причина');
      await _tap(t, 'refund-submit');
      expect(
        t.widget<TextField>(find.byKey(const Key('refund-amount'))).readOnly,
        isFalse,
      );
      await _tap(t, 'refund-submit');
      expect(api.refundCalls[0].$1, isNot(api.refundCalls[1].$1));
    },
  );

  testWidgets('refund is hidden without FINANCE_WRITE', (t) async {
    _phone(t);
    await t.pumpWidget(
      _app(
        FinanceScreen(api: FakeOrders(), finance: FakeFinance()),
        access: await _access({'FINANCE_READ'}),
      ),
    );
    await t.pumpAndSettle();
    await _tap(t, 'payment-p1');
    expect(find.byKey(const Key('pay-card')), findsOneWidget);
    expect(find.byKey(const Key('pay-refund')), findsNothing);
  });

  testWidgets('refunds, accruals with their card, and the server export', (
    t,
  ) async {
    _phone(t);
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final api = FakeFinance();
    await t.pumpWidget(_app(FinanceScreen(api: FakeOrders(), finance: api)));
    await t.pumpAndSettle();
    await _tap(t, 'fin-tab-refunds');
    expect(find.textContaining('Не выполнено'), findsOneWidget);
    expect(find.textContaining('Оператор'), findsOneWidget);
    await _tap(t, 'fin-tab-payouts');
    await _tap(t, 'payout-c1');
    expect(find.byKey(const Key('leg-l1')), findsOneWidget);
    await _tap(t, 'ops-back');
    await _tap(t, 'fin-export');
    await _tap(t, 'export-run');
    expect(api.exports, ['payouts']);
    expect(copied, 'a,b\r\n1,2');
    expect(find.textContaining('обрезан'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('disputes: server counts and filters', (t) async {
    _phone(t);
    final cases = FakeCases();
    await t.pumpWidget(_app(QueueScreen(api: FakeApi([]), cases: cases)));
    await t.pumpAndSettle();
    expect(find.textContaining('Все споры (14)'), findsOneWidget);
    await _tap(t, 'disputes-export');
    expect(cases.exports.single, (null, null, ''));
    await _tap(t, 'seg-menu');
    await _tap(t, 'seg-resolved');
    await _tap(t, 'disputes-reason-menu');
    await _tap(t, 'disputes-reason-quality');
    await _tap(t, 'disputes-sort');
    expect(cases.queries.last, ('resolved', 'quality', true));
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'dispute card: payment, evidence by author, decision with refund',
    (t) async {
      _phone(t, size: const Size(400, 3200));
      final cases = FakeCases();
      await t.pumpWidget(_app(QueueScreen(api: FakeApi([]), cases: cases)));
      await t.pumpAndSettle();
      await _tap(t, 'dispute-d1');
      expect(find.textContaining('Доказательства клиента'), findsOneWidget);
      await _tap(t, 'decide');
      expect(cases.decisions, isEmpty, reason: 'explanation too short');
      await t.enterText(
        find.byKey(const Key('resolution')),
        'Возвращаем часть оплаты',
      );
      await t.enterText(find.byKey(const Key('decide-refund')), '9000');
      await _tap(t, 'decide');
      expect(cases.decisions, isEmpty, reason: 'more than refundable');
      await t.enterText(find.byKey(const Key('decide-refund')), '500');
      cases.decideError = Exception('timeout');
      await _tap(t, 'decide');
      await _tap(t, 'decide-confirm');
      cases.decideError = null;
      await _tap(t, 'decide');
      expect(cases.decisions.length, 2);
      expect(cases.decisions[0], cases.decisions[1]);
      expect(find.byKey(const Key('dispute-resolution')), findsOneWidget);
      expect(find.textContaining('Оператор'), findsWidgets);
    },
  );

  testWidgets('dispute card: no decision without DISPUTES_RESOLVE', (t) async {
    _phone(t, size: const Size(400, 3200));
    await t.pumpWidget(
      _app(
        DisputeScreen(
          dispute: Dispute(
            id: 'd1',
            bookingId: 'b1',
            reason: 'quality',
            description: 'x',
            status: DisputeStatus.open,
            createdAt: _at,
          ),
          api: FakeApi([]),
          cases: FakeCases(),
        ),
        access: await _access({'ORDERS_READ'}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-no-permission')), findsOneWidget);
    expect(find.byKey(const Key('decide')), findsNothing);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('360 dp, double text, $lang: no overflow on the new screens', (
      t,
    ) async {
      _phone(t, size: const Size(360, 800), lang: lang);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> walk(Widget home, String? open) async {
        await t.pumpWidget(_app(KeyedSubtree(key: UniqueKey(), child: home)));
        await t.pumpAndSettle();
        if (open != null) {
          await t.scrollUntilVisible(
            find.byKey(Key(open)),
            300,
            scrollable: find.byType(Scrollable).last,
          );
          await _tap(t, open);
        }
        for (var i = 0; i < 12; i++) {
          await t.drag(
            find.byType(Scrollable).last,
            const Offset(0, -600),
            warnIfMissed: false,
          );
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull, reason: '$lang $open');
      }

      FinanceScreen finance() =>
          FinanceScreen(api: FakeOrders(), finance: FakeFinance());
      await walk(finance(), null);
      await walk(finance(), 'payment-p1');
      await walk(QueueScreen(api: FakeApi([]), cases: FakeCases()), null);
      final d = Dispute(
        id: 'd1',
        bookingId: 'b1',
        reason: 'quality',
        description: 'x',
        status: DisputeStatus.open,
        createdAt: _at,
      );
      await walk(
        DisputeScreen(dispute: d, api: FakeApi([]), cases: FakeCases()),
        null,
      );
    });
  }

  if (shotsEnabled) {
    for (final (name, screen, taps) in [
      ('fin061', () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()), <String>[]),
      ('fin062', () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()), ['payment-p1']),
      ('dsp067', () => QueueScreen(api: FakeApi([]), cases: FakeCases()), <String>[]),
      ('dsp068', () => QueueScreen(api: FakeApi([]), cases: FakeCases()), ['dispute-d1']),
    ]) {
      testWidgets('capture desktop $name', (t) async {
        await captureScreen(
          t,
          '$name-after-local-desktop-ru',
          screen(),
          logical: const Size(1440, 900),
          settle: (t) async {
            await t.pumpAndSettle();
            for (final k in taps) {
              await _tap(t, k);
            }
          },
        );
      });
    }
    for (final (name, screen, taps) in [
      (
        'fin061',
        () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()),
        <String>[],
      ),
      (
        'fin062',
        () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()),
        ['payment-p1'],
      ),
      (
        'fin063',
        () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()),
        ['fin-tab-refunds'],
      ),
      (
        'fin065',
        () => FinanceScreen(api: FakeOrders(), finance: FakeFinance()),
        ['fin-tab-payouts', 'payout-c1'],
      ),
      (
        'dsp067',
        () => QueueScreen(api: FakeApi([]), cases: FakeCases()),
        <String>[],
      ),
      (
        'dsp068',
        () => QueueScreen(api: FakeApi([]), cases: FakeCases()),
        ['dispute-d1'],
      ),
    ]) {
      testWidgets('capture $name', (t) async {
        await captureScreen(
          t,
          '$name-after-local-phone-ru',
          screen(),
          logical: Size(400, name == 'dsp068' ? 2000 : 1100),
          settle: (t) async {
            await t.pumpAndSettle();
            for (final k in taps) {
              await _tap(t, k);
            }
          },
        );
      });
    }
  }
}
