import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/order_completion_api.dart';
import 'package:zangar_business/ui/complete_order_screen.dart';
import 'package:zangar_business/ui/order_history_screen.dart';
import 'package:zangar_business/orders/work_report.dart';
import 'package:zangar_business/payments/payment_models.dart';
import 'package:zangar_business/payments/payments_api.dart';
import 'package:zangar_business/ui/estimate_detail_screen.dart';
import 'package:zangar_business/ui/estimate_edit_screen.dart';
import 'package:zangar_business/ui/decline_screen.dart';
import 'package:zangar_business/ui/incoming_order_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/reschedule_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

const _logical = Size(390, 844);

const _team = [
  Specialist(id: 'sp1', name: 'Ерлан Садыков', linked: true, active: true),
  Specialist(id: 'sp2', name: 'Асхат Мухтаров', linked: true, active: true),
  Specialist(id: 'sp3', name: 'Данияр Касымов', linked: true, active: true, available: false),
];

Order flowOrder(OrderStatus status, {String? master, DateTime? deadline}) {
  final now = CityTime.now();
  return Order(
    id: 'o1',
    status: status,
    serviceId: 'svc1',
    serviceTitle: 'Замена смесителя',
    slot: now.copyWith(hour: 14, minute: 0, second: 0, millisecond: 0, microsecond: 0),
    slotMinutes: 60,
    street: 'ул. Абая, 24',
    apartment: '18',
    version: 1,
    orderNumber: 'Z-100042',
    note: 'Кран на кухне подтекает, вода под раковиной.',
    priceType: 'fixed',
    priceFrom: 8000,
    customerName: 'Алия Н.',
    specialistId: master,
    specialistName: master == null ? null : 'Ерлан Садыков',
    decisionDeadline: deadline,
  );
}

class _RefusingAssign extends FakeApi {
  _RefusingAssign(super.orders) : super(team: _team);
  @override
  Future<Order> assign(String id, String specialistId) async => throw const OrdersApiException(409, 'slot_conflict');
}

Future<void> _tap(WidgetTester t, String key, {bool settle = true}) async {
  await t.tap(find.byKey(Key(key)));
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void registerOrderFlowCaptures() {
  FakeApi api(Order o) => FakeApi([o], team: _team);
  Order pending([Duration left = const Duration(minutes: 6)]) => flowOrder(OrderStatus.pending, deadline: CityTime.now().add(left));

  testWidgets('capture accept sheet states', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, FakeApi a, List<String> taps, {bool settleLast = true}) => captureScreen(
      t,
      name,
      // The sheet closes back to a page below, as it does in the app.
      Builder(
        key: UniqueKey(),
        builder: (context) => GestureDetector(
          key: const Key('open-request'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => IncomingOrderScreen(api: a, order: a.orders.single))),
          child: const Scaffold(body: SizedBox.expand()),
        ),
      ),
      logical: _logical,
      settle: (t) async {
        await t.pumpAndSettle();
        await _tap(t, 'open-request');
        for (var i = 0; i < taps.length; i++) {
          await _tap(t, taps[i], settle: settleLast || i < taps.length - 1);
        }
      },
    );

    await shot('v31_040', api(pending()), ['incoming-accept']);
    final slow = api(pending())..gate = Completer();
    await shot('v31_042', slow, ['incoming-accept', 'pick-confirm'], settleLast: false);
    slow.gate!.complete();
    await t.pumpAndSettle();
    await shot('v31_045', _RefusingAssign([pending()]), ['incoming-accept', 'pick-confirm']);
    final late = api(pending(const Duration(seconds: -1)))..stale = true;
    await shot('v31_046', late, ['incoming-accept', 'pick-confirm']);
    await shot('v31_044', api(pending()), ['incoming-accept', 'accept-without']);
    await shot('v31_043', api(pending()), ['incoming-accept', 'pick-confirm']);
  });

  testWidgets('capture order dialogs and actions', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, Order o, List<String> taps) => captureScreen(
      t,
      name,
      OrderScreen(key: UniqueKey(), api: api(o), order: o),
      logical: _logical,
      settle: (t) async {
        await t.pumpAndSettle();
        for (final key in taps) {
          await _tap(t, key);
        }
      },
    );

    await shot('v31_038', flowOrder(OrderStatus.confirmed), ['order-menu']);
    await shot('v31_039', flowOrder(OrderStatus.assigned, master: 'sp1'), ['order-call-customer']);
    await shot('v31_050', flowOrder(OrderStatus.assigned, master: 'sp1'), ['action-cancel']);
  });
}

void registerOrderFormCaptures() {
  testWidgets('capture decline and reschedule', skip: !shotsEnabled, (t) async {
    final now = CityTime.now();
    final a = FakeApi([flowOrder(OrderStatus.assigned, master: 'sp1')], team: _team)
      ..slotData = [
        for (final h in [9, 10, 11, 13, 15, 16])
          OrderSlot(start: '2026-12-31T${'$h'.padLeft(2, '0')}:00:00+05:00', at: now.copyWith(hour: h, minute: 0), available: true),
      ];
    await captureScreen(t, 'v31_051', DeclineOrderScreen(order: flowOrder(OrderStatus.pending)), logical: _logical);
    await captureScreen(t, 'v31_052', RescheduleScreen(api: a, order: a.orders.single), logical: _logical);
  });
}

const flowEstimate = OrderEstimate(
  id: 'e1',
  extra: false,
  title: 'Замена смесителя',
  amountTenge: 9500,
  status: EstimateStatus.proposed,
  lines: [
    EstimateLine(id: 'l1', kind: 'service', title: 'Замена смесителя', qty: 1, unit: 'усл', unitPriceTenge: 8000, lineTotalTenge: 8000, position: 0),
    EstimateLine(id: 'l2', kind: 'material', title: 'Гибкая подводка', qty: 2, unit: 'шт', unitPriceTenge: 750, lineTotalTenge: 1500, position: 1),
  ],
);

class _WorkApi extends FakeApi implements WorkReportApi {
  _WorkApi(super.orders) : super(team: _team);
  @override
  Future<void> reviseEstimate(String id, String estimateId, {required String title, required int amountTenge, String? note, List<EstimateDraftLine> lines = const []}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void registerOrderEstimateCaptures() {
  testWidgets('capture estimate', skip: !shotsEnabled, (t) async {
    final a = _WorkApi([flowOrder(OrderStatus.inProgress, master: 'sp1')])..estimateData = [flowEstimate];
    await captureScreen(t, 'v31_053', EstimateDetailScreen(api: a, order: a.orders.single, estimate: flowEstimate), logical: _logical);
    await captureScreen(t, 'v31_054', EstimateEditScreen(api: a, order: a.orders.single, estimate: flowEstimate), logical: _logical);
  });
}

class _DoneApi extends _WorkApi implements OrderCompletionApi {
  _DoneApi(super.orders);
  @override
  Future<bool> canComplete() async => true;
  @override
  Future<Order> complete(String id, String reason) async => orders.single;
  @override
  Future<WorkReport> report(String id) async =>
      const WorkReport(note: MasterNote(comment: 'Заменил смеситель и подводку, протечки нет.', byBusiness: false));
  @override
  Future<List<OrderPhoto>> photos(String id) async => [
    for (var i = 0; i < 4; i++) OrderPhoto(id: 'p$i', kind: i < 2 ? 'before' : 'after', sizeBytes: 1),
  ];
  @override
  Future<List<OrderEvent>> events(String id) async {
    OrderEvent e(String action, int h, int m, [String role = 'partner']) =>
        OrderEvent(action: action, fromStatus: null, toStatus: '', actorRole: role, at: CityTime.now().copyWith(hour: h, minute: m));
    return [e('create', 11, 2, 'customer'), e('confirm', 11, 8), e('assign', 11, 8), e('estimate_approved', 14, 20, 'customer'), e('start', 14, 5), e('reschedule', 14, 25)];
  }
}

void registerOrderReportCaptures() {
  testWidgets('capture photo report, completion and history', skip: !shotsEnabled, (t) async {
    final o = flowOrder(OrderStatus.inProgress, master: 'sp1');
    final a = _DoneApi([o])..estimateData = [flowEstimate];
    await captureScreen(t, 'v31_055', OrderPhotosScreen(api: a, order: o), logical: _logical);
    await captureScreen(t, 'v31_056', CompleteOrderScreen(api: a, order: o), logical: _logical);
    await captureScreen(t, 'v31_057', OrderHistoryScreen(api: a, order: o), logical: _logical);
  });
}

class _Payments implements PaymentsApi {
  @override
  Future<OrderPayment> orderPayment(String id) async => OrderPayment(
    mode: 'direct',
    orderId: id,
    amountTenge: 9500,
    canConfirm: true,
    methods: const ['kaspi_qr'],
    payment: Payment(id: 'pm1', orderId: id, status: 'processing', amountTenge: 9500, method: 'kaspi_qr', claimedAt: CityTime.now()),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PaidApi extends _DoneApi implements PaymentsProvider {
  _PaidApi(super.orders);
  @override
  PaymentsApi get payments => _Payments();
}

void registerOrderStatusCaptures() {
  testWidgets('capture order states', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, FakeApi api) =>
        captureScreen(t, name, OrderScreen(key: UniqueKey(), api: api, order: api.orders.single), logical: _logical);
    const approved = OrderEstimate(id: 'e1', extra: false, title: 'Замена смесителя', amountTenge: 9500, status: EstimateStatus.approved);
    await shot(
      'v31_035',
      _DoneApi([flowOrder(OrderStatus.inProgress, master: 'sp1')])..estimateData = [approved],
    );
    await shot(
      'v31_037',
      _PaidApi([flowOrder(OrderStatus.completed, master: 'sp1')])
        ..estimateData = [approved]
        ..feedbackData = OrderFeedback(review: OrderReview(rating: 5, comment: '', createdAt: CityTime.now())),
    );
    await shot(
      'v31_058',
      FakeApi([flowOrder(OrderStatus.cancelled)], team: _team)
        ..eventData = [
          OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: CityTime.now().copyWith(hour: 9, minute: 12)),
          OrderEvent(action: 'cancel', toStatus: 'cancelled', actorRole: 'consumer', at: CityTime.now().copyWith(hour: 12, minute: 40)),
        ],
    );
    await shot('v31_033', FakeApi([flowOrder(OrderStatus.confirmed)], team: _team));
  });
}
