import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/order_actions/order_chat_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/dispute_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/admin_fakes.dart';
import 'ui_test.dart' show FakeApi;

/// A dispute on an order still in progress (Figma 9417:740259): the operator upholds it by completing the order for the
/// whole amount or cancelling it, or rejects it.
final _at = DateTime(2026, 12, 28, 18, 52);

DisputeCaseDetail unfinishedDetail({
  String status = 'open',
  String orderStatus = 'in_progress',
  String? resolution,
  String openedBy = 'consumer',
}) => (
  id: 'd1',
  bookingId: 'b1',
  orderNumber: 'Z-101069',
  serviceTitle: 'Замена смесителя',
  partnerName: 'СанТехПро',
  specialistName: 'Ерлан С.',
  clientSubject: 'opaque',
  reason: 'price',
  description: 'Мастер предложил 12 000 ₸, а договаривались на 8 000 ₸. Завершить заказ не могу',
  status: status,
  resolution: resolution,
  resolvedByName: null,
  createdAt: _at,
  resolvedAt: resolution == null ? null : _at,
  orderStatus: orderStatus,
  priceType: 'from',
  priceFrom: 12000,
  currency: 'KZT',
  slot: _at,
  payment: null,
  messages: 0,
  evidence: const [],
  clientDisputes: 1,
  partnerDisputes: 3,
  openedBy: openedBy,
);

ControlEstimate _offer(int amount, String status, {String title = 'Смета'}) =>
    ControlEstimate(id: '$amount', kind: 'estimate', title: title, amountTenge: amount, status: status, createdAt: _at);

typedef Decision = ({String key, String outcome, int? refund, String? action, int? amount});

class _Chat implements OrderChatReviewApi {
  var reads = 0;

  @override
  Future<OrderChatPage> chat(String orderId, {int? before}) async {
    reads++;
    return (messages: [(seq: 1, fromClient: true, body: 'Договаривались на 8 000 ₸.', at: _at)], hasMore: false);
  }
}

class UnfinishedCases implements DisputeCasesApi, DisputeOrderSources {
  final decisions = <Decision>[];
  Object? decideError;
  DisputeCaseDetail current = unfinishedDetail();
  List<ControlEstimate> offers = [_offer(11000, 'withdrawn'), _offer(12000, 'rejected'), _offer(9500, 'proposed')];
  final chatApi = _Chat();

  @override
  OrderChatReviewApi get orderChat => chatApi;

  @override
  Future<List<ControlEstimate>> estimates(String bookingId) async => offers;

  @override
  Future<DisputeCaseDetail> detail(String id) async => current;

  @override
  Future<DisputeDecisionResult> decide(
    String id, {
    required String idempotencyKey,
    required String outcome,
    required String resolution,
    int? refundTenge,
    String? orderAction,
    int? amountTenge,
  }) async {
    decisions.add((key: idempotencyKey, outcome: outcome, refund: refundTenge, action: orderAction, amount: amountTenge));
    if (decideError != null) throw decideError!;
    current = unfinishedDetail(
      status: outcome,
      orderStatus: switch (orderAction) {
        'complete' => 'completed',
        'cancel' => 'cancelled',
        _ => 'in_progress',
      },
      resolution: resolution,
    );
    if (amountTenge != null) offers = [_offer(amountTenge, 'approved', title: 'Решение оператора')];
    return (dispute: current, refundedTenge: 0, returnRequestedTenge: 0, replayed: false);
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
  }) async => (total: 0, counts: (open: 0, resolved: 0, rejected: 0, cancelled: 0), items: <DisputeCaseRow>[]);

  @override
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to}) async => '';
}

final _dispute = Dispute(
  id: 'd1',
  bookingId: 'b1',
  reason: 'price',
  description: 'x',
  status: DisputeStatus.open,
  createdAt: _at,
);

Future<void> _pump(
  WidgetTester t,
  UnfinishedCases cases, {
  Size size = const Size(390, 3200),
  String lang = 'ru',
  Set<String>? permissions,
  ValueChanged<DisputeDecisionResult>? onDecided,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  ControlAccess? access;
  if (permissions != null) {
    access = ControlAccess(admin: FakeAdmin()..perms = permissions);
    await access.load();
  }
  final screen = DisputeScreen(
    dispute: _dispute,
    api: FakeApi([]),
    cases: cases,
    embedded: onDecided != null,
    onDecided: onDecided,
  );
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => access == null ? child! : AccessScope(access: access, child: child!),
      home: Scaffold(body: screen),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f.last);
  await t.pumpAndSettle();
  await t.tap(f.last);
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String key, String text) async {
  await t.enterText(find.byKey(Key(key)), text);
  await t.pumpAndSettle();
}

bool _canSubmit(WidgetTester t) => t.widget<FilledButton>(find.byKey(const Key('decide'))).onPressed != null;

Future<void> _fill(WidgetTester t, {String action = 'action-cancel'}) async {
  await _tap(t, action);
  await _type(t, 'resolution', 'Подводку согласовали в чате');
}

void main() {
  testWidgets('card: who opened it, proposed amounts, chat only on request, no refund field', (t) async {
    final cases = UnfinishedCases();
    await _pump(t, cases);
    expect(find.textContaining('открыл клиент'), findsOneWidget);
    expect(find.textContaining(RegExp(r'11\s000\s₸ · отозвана')), findsOneWidget);
    expect(find.textContaining(RegExp(r'9\s500\s₸ · ждёт решения клиента')), findsOneWidget);
    expect(find.text('Предложено'), findsOneWidget);
    expect(find.byKey(const Key('decide-refund')), findsNothing);
    expect(find.byKey(const Key('decide-amount')), findsNothing);
    expect(cases.chatApi.reads, 0, reason: 'every read is audited');
    await _tap(t, 'chat-review-open');
    expect(cases.chatApi.reads, 1);
    expect(find.textContaining('Договаривались'), findsWidgets);
  });

  testWidgets('a company dispute says so; chat needs CHAT_REVIEW; decision needs DISPUTES_RESOLVE', (t) async {
    final cases = UnfinishedCases()..current = unfinishedDetail(openedBy: 'business');
    await _pump(t, cases, permissions: {'ORDERS_READ'});
    expect(find.textContaining('открыла компания'), findsOneWidget);
    expect(find.byKey(const Key('order-chat-review')), findsNothing);
    expect(find.byKey(const Key('dispute-no-permission')), findsOneWidget);
    expect(find.byKey(const Key('decide')), findsNothing);
  });

  testWidgets('upholding needs an order action; completing needs 1..10 000 000', (t) async {
    final cases = UnfinishedCases();
    await _pump(t, cases);
    await _type(t, 'resolution', 'Подводку согласовали в чате');
    await _tap(t, 'decide');
    expect(find.text('Выберите действие с заказом: завершить с суммой или отменить.'), findsOneWidget);
    expect(_canSubmit(t), isFalse);
    await _tap(t, 'action-complete');
    expect(_canSubmit(t), isTrue);
    for (final bad in ['', '0', '10000001', '9500,5']) {
      await _type(t, 'decide-amount', bad);
      await _tap(t, 'decide');
      expect(find.text('Целые тенге от 1 до 10\u00a0000\u00a0000'), findsOneWidget, reason: bad);
      expect(_canSubmit(t), isFalse);
    }
    expect(cases.decisions, isEmpty);
    await _type(t, 'decide-amount', '9 500');
    await _tap(t, 'decide');
    expect(find.textContaining(RegExp(r'будет завершён на 9\s500\s₸')), findsOneWidget);
    await _tap(t, 'decide-confirm');
    final d = cases.decisions.single;
    expect((d.outcome, d.action, d.amount, d.refund), ('resolved', 'complete', 9500, null));
    expect(d.key, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(find.textContaining(RegExp(r'Заказ завершён, согласованная сумма 9\s500\s₸')), findsOneWidget);
  });

  testWidgets('cancelling sends no amount and says there are no penalties', (t) async {
    final cases = UnfinishedCases();
    await _pump(t, cases);
    await _fill(t);
    await _tap(t, 'decide');
    expect(find.textContaining('отменён без штрафов и комиссий'), findsOneWidget);
    await _tap(t, 'decide-confirm');
    final d = cases.decisions.single;
    expect((d.outcome, d.action, d.amount), ('resolved', 'cancel', null));
    expect(find.textContaining('Заказ отменён. Штрафы'), findsOneWidget);
  });

  testWidgets('rejecting takes no order action; a short explanation blocks it', (t) async {
    final cases = UnfinishedCases();
    await _pump(t, cases);
    await _tap(t, 'action-cancel');
    await _tap(t, 'outcome-rejected');
    expect(find.byKey(const Key('action-cancel')), findsNothing);
    await _type(t, 'resolution', 'ок');
    await _tap(t, 'decide');
    expect(find.byKey(const Key('decide-error')), findsOneWidget);
    expect(cases.decisions, isEmpty);
    await _type(t, 'resolution', 'Сумма согласована');
    await _tap(t, 'decide');
    expect(find.textContaining('Заказ останется в работе'), findsOneWidget);
    await _tap(t, 'decide-confirm');
    final d = cases.decisions.single;
    expect((d.outcome, d.action, d.amount, d.refund), ('rejected', null, null, null));
  });

  testWidgets('in the queue the ended order stays on screen until «next»', (t) async {
    final cases = UnfinishedCases();
    final next = <DisputeDecisionResult>[];
    await _pump(t, cases, size: const Size(1184, 1800), onDecided: next.add);
    await _fill(t);
    await _tap(t, 'decide');
    await _tap(t, 'decide-confirm');
    expect(next, isEmpty);
    await _tap(t, 'dispute-next');
    expect(next.single.dispute.orderStatus, 'cancelled');
  });

  testWidgets('a rejected claim in the queue says the order stays and waits for «next»', (t) async {
    final next = <DisputeDecisionResult>[];
    await _pump(t, UnfinishedCases(), size: const Size(1184, 1800), onDecided: next.add);
    await _tap(t, 'outcome-rejected');
    await _type(t, 'resolution', 'Сумма согласована');
    await _tap(t, 'decide');
    await _tap(t, 'decide-confirm');
    expect(find.textContaining('Заказ остаётся в работе'), findsOneWidget);
    await _tap(t, 'dispute-next');
    expect(next.single.dispute.status, 'rejected');
  });

  testWidgets('no answer: the form locks and the retry repeats the same request with the same key', (t) async {
    final cases = UnfinishedCases()..decideError = Exception('timeout');
    await _pump(t, cases);
    await _fill(t, action: 'action-complete');
    await _type(t, 'decide-amount', '9500');
    await _tap(t, 'decide');
    await _tap(t, 'decide-confirm');
    expect(t.widget<TextField>(find.byKey(const Key('decide-amount'))).readOnly, isTrue);
    cases.decideError = null;
    await _tap(t, 'decide');
    expect(cases.decisions.length, 2);
    expect(cases.decisions[0], cases.decisions[1]);
  });

  testWidgets('409 invalid_state: «already decided», refreshing the card shows the truth', (t) async {
    final cases = UnfinishedCases()..decideError = const ControlApiException(409, 'invalid_state');
    await _pump(t, cases);
    await _fill(t);
    await _tap(t, 'decide');
    await _tap(t, 'decide-confirm');
    expect(find.text('Спор уже решён'), findsOneWidget);
    cases.current = unfinishedDetail(status: 'resolved', orderStatus: 'cancelled', resolution: 'Решил другой оператор');
    await t.tap(find.text('Обновить карточку'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decide')), findsNothing);
    expect(find.textContaining('Решил другой оператор'), findsWidgets);
  });

  for (final (code, status, text) in [
    ('order_action_required', 422, 'Заказ не завершён'),
    ('order_action_invalid', 422, 'Это действие недоступно'),
    ('idempotency_conflict', 409, 'уже отправлен с другими данными'),
  ]) {
    testWidgets('$code is explained, the card is read again and the next send uses a new key', (t) async {
      final cases = UnfinishedCases()..decideError = ControlApiException(status, code);
      await _pump(t, cases);
      await _fill(t);
      await _tap(t, 'decide');
      await _tap(t, 'decide-confirm');
      expect(find.textContaining(text), findsOneWidget);
      cases.decideError = null;
      await _tap(t, 'decide');
      await _tap(t, 'decide-confirm');
      expect(cases.decisions.length, 2);
      expect(cases.decisions[0].key, isNot(cases.decisions[1].key));
    });
  }

  for (final lang in ['kk', 'en']) {
    testWidgets('390 px, double text, $lang: the unfinished-order card does not overflow', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(t, UnfinishedCases(), size: const Size(390, 5200), lang: lang);
      await _tap(t, 'action-complete');
      await _tap(t, 'decide');
      expect(t.takeException(), isNull);
    });
  }

  test('API: openedBy is read and the order action and amount are sent without a refund', () async {
    final log = <http.Request>[];
    Map<String, dynamic> detail() => {
      'id': 'd1',
      'bookingId': 'b1',
      'orderNumber': 'Z-1',
      'serviceTitle': 'Смеситель',
      'partnerName': 'СанТехПро',
      'clientSubject': 'c',
      'reason': 'price',
      'description': 'x',
      'status': 'resolved',
      'createdAt': '2026-12-28T10:00:00Z',
      'orderStatus': 'completed',
      'messages': 0,
      'evidence': <Object>[],
      'clientDisputes': 1,
      'partnerDisputes': 1,
      'openedBy': 'business',
    };
    final api = HttpDisputeCasesApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        log.add(build() as http.Request);
        return http.Response(
          jsonEncode({'dispute': detail(), 'refundedTenge': 0}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      },
    );
    final r = await api.decide(
      'd1',
      idempotencyKey: 'k1',
      outcome: 'resolved',
      resolution: ' Согласовано ',
      orderAction: 'complete',
      amountTenge: 9500,
    );
    expect(r.dispute.openedBy, 'business');
    expect(log.single.headers['Idempotency-Key'], 'k1');
    expect(jsonDecode(log.single.body), {
      'outcome': 'resolved',
      'resolution': 'Согласовано',
      'orderAction': 'complete',
      'amountTenge': 9500,
    });
  });
}
