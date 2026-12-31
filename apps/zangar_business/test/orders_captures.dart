import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/ui/employee_profile_route.dart';
import 'package:zangar_business/orders/models.dart';

import 'support/incoming_order_fixture.dart';

import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/dispute_detail_screen.dart';
import 'package:zangar_business/ui/disputes_screen.dart';
import 'package:zangar_business/ui/estimate_detail_screen.dart';
import 'package:zangar_business/ui/order_accepted_screen.dart';
import 'package:zangar_business/ui/order_history_screen.dart';
import 'package:zangar_business/ui/today_screen.dart';

import 'support/shot.dart';
import 'capture_fixtures.dart';
import 'order_review_ui_test.dart' show PhotoFake;
import 'work_report_test.dart' show WorkFake;
import 'package:zangar_business/orders/work_report.dart';
import 'package:zangar_design/zangar_design.dart';

void registerOrdersCaptures() {
  testWidgets('capture order detail', skip: !shotsEnabled, (t) async {
    final base = captureOrdersApi();
    final a = PhotoFake(base.orders)
      ..team = base.team
      ..statsById['sp1'] = const SpecialistStats(specialistId: 'sp1', completedOrders: 124, activeOrders: 1, publishedReviews: 126, ratingAvg: 4.9);
    final at = CityTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: at.copyWith(hour: 14, minute: 20)),
      OrderEvent(action: 'confirm', fromStatus: 'pending', toStatus: 'confirmed', actorRole: 'business', at: at.copyWith(hour: 14, minute: 32)),
      OrderEvent(action: 'assign', fromStatus: 'confirmed', toStatus: 'assigned', actorRole: 'business', at: at.copyWith(hour: 14, minute: 36)),
    ];
    final o = Order(
      id: 'o9',
      status: OrderStatus.assigned,
      serviceId: 'svc1',
      serviceTitle: 'Замена смесителя',
      slot: DateTime(2026, 12, 14, 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      note: 'Старый смеситель течёт, нужно заменить на новый.',
      version: 2,
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      customerName: 'Ануар М.',
      problemPhotoCount: 2,
    );
    await captureScreen(t, 'order_detail', withEmployeeProfile(OrderScreen(order: o, api: a)));
    await captureScreen(
      t,
      'order_detail_more',
      withEmployeeProfile(OrderScreen(order: o, api: a)),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).first, const Offset(0, -520));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'replace_picker',
      OrderScreen(order: o, api: a),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-assign')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture incoming order', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    await captureScreen(t, 'order_incoming', incomingOrderFixture(a));
  });

  for (final (name, status, master) in [('order_no_master', OrderStatus.confirmed, false), ('order_assigned', OrderStatus.assigned, true)]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      final a = captureOrdersApi();
      final order = Order(
        id: 'v31',
        status: status,
        serviceTitle: 'Замена смесителя',
        slot: CityTime.now().copyWith(hour: 14, minute: 0),
        street: 'ул. Абая, 24',
        apartment: '18',
        version: 1,
        serviceId: 'svc1',
        orderNumber: 'Z-100042',
        note: 'Кран на кухне подтекает, вода под раковиной.',
        priceType: 'fixed',
        priceFrom: 8000,
        customerName: 'Алия Н.',
        specialistId: master ? 'sp1' : null,
        specialistName: master ? 'Ерлан Садыков' : null,
      );
      a.orders = [order];
      await captureScreen(t, name, OrderScreen(order: order, api: a));
    });
  }

  testWidgets('capture disputes', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final now = CityTime.now();
    a.disputeListData = [
      PartnerDisputeItem(
        id: 'd1',
        bookingId: 'o1',
        orderNumber: 'HS-45829',
        serviceTitle: 'Замена смесителя',
        reason: 'quality',
        description: 'Протекает смеситель после замены',
        status: DisputeStatus.open,
        createdAt: now.copyWith(hour: 16, minute: 42),
      ),
      PartnerDisputeItem(
        id: 'd2',
        bookingId: 'o2',
        orderNumber: 'HS-45790',
        serviceTitle: 'Установка розетки',
        reason: 'price',
        description: 'Клиент оспаривает итоговую сумму',
        status: DisputeStatus.resolved,
        createdAt: now.copyWith(hour: 12, minute: 10),
      ),
      PartnerDisputeItem(
        id: 'd3',
        bookingId: 'o3',
        orderNumber: 'HS-45631',
        serviceTitle: 'Ремонт унитаза',
        reason: 'no_show',
        description: 'Мастер не приехал в согласованное время',
        status: DisputeStatus.rejected,
        createdAt: now.subtract(const Duration(days: 1)).copyWith(hour: 14, minute: 5),
      ),
    ];
    await captureScreen(t, 'disputes', DisputesScreen(api: a));
  });

  testWidgets('capture decline', skip: !shotsEnabled, (t) async {
    final rich = Order(
      id: 'o23',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(
      t,
      'decline',
      OrderScreen(order: rich, api: captureOrdersApi()),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-decline')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture assign picker', skip: !shotsEnabled, (t) async {
    final seeded = captureOrdersApi();
    seeded.statsById['sp1'] = const SpecialistStats(
      specialistId: 'sp1',
      completedOrders: 124,
      activeOrders: 1,
      publishedReviews: 126,
      ratingAvg: 4.9,
    );
    seeded.statsById['sp2'] = const SpecialistStats(
      specialistId: 'sp2',
      completedOrders: 98,
      activeOrders: 0,
      publishedReviews: 40,
      ratingAvg: 4.8,
    );
    final confirmed = Order(
      id: 'o21',
      status: OrderStatus.confirmed,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(
      t,
      'assign_picker',
      OrderScreen(order: confirmed, api: seeded),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-assign')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture reschedule', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    a.slotData = [
      OrderSlot(start: '2026-12-16T10:00:00+05:00', at: DateTime(2026, 12, 16, 10), available: true),
      OrderSlot(start: '2026-12-16T12:00:00+05:00', at: DateTime(2026, 12, 16, 12), available: true),
      OrderSlot(start: '2026-12-16T14:00:00+05:00', at: DateTime(2026, 12, 16, 14), available: false),
      OrderSlot(start: '2026-12-16T16:00:00+05:00', at: DateTime(2026, 12, 16, 16), available: true),
    ];
    final assigned = Order(
      id: 'o26',
      status: OrderStatus.assigned,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(
      t,
      'reschedule',
      OrderScreen(order: assigned, api: a),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-reschedule')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture order history', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final now = CityTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: now.copyWith(hour: 14, minute: 20)),
      OrderEvent(
        action: 'confirm',
        fromStatus: 'pending',
        toStatus: 'confirmed',
        actorRole: 'business',
        at: now.copyWith(hour: 14, minute: 32),
      ),
      OrderEvent(
        action: 'assign',
        fromStatus: 'confirmed',
        toStatus: 'assigned',
        actorRole: 'business',
        at: now.copyWith(hour: 14, minute: 36),
      ),
      OrderEvent(
        action: 'estimate_approved',
        fromStatus: 'in_progress',
        toStatus: 'in_progress',
        actorRole: 'consumer',
        at: now.copyWith(hour: 14, minute: 50),
      ),
      OrderEvent(
        action: 'complete',
        fromStatus: 'in_progress',
        toStatus: 'completed',
        actorRole: 'pro',
        at: now.copyWith(hour: 16, minute: 45),
      ),
      OrderEvent(
        action: 'completion_confirmed',
        fromStatus: 'completed',
        toStatus: 'completed',
        actorRole: 'consumer',
        at: now.copyWith(hour: 17, minute: 0),
      ),
    ];
    a.photoList = [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048), OrderPhoto(id: 'p2', kind: 'after', sizeBytes: 4096)];
    final done = Order(
      id: 'o29',
      status: OrderStatus.completed,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'order_history', OrderHistoryScreen(api: a, order: done));
  });

  testWidgets('capture estimate detail', skip: !shotsEnabled, (t) async {
    final a = WorkFake(captureOrdersApi().orders);
    final created = CityTime.now().copyWith(hour: 14, minute: 32, second: 0, millisecond: 0, microsecond: 0);
    final estimate = OrderEstimate(
      id: 'e25',
      extra: false,
      title: 'Замена смесителя',
      amountTenge: 18000,
      status: EstimateStatus.proposed,
      createdAt: created,
      lines: [
        EstimateLine(
          id: 'l1',
          kind: 'service',
          title: 'Замена смесителя',
          qty: 1,
          unit: 'шт',
          unitPriceTenge: 12000,
          lineTotalTenge: 12000,
          position: 0,
        ),
        EstimateLine(
          id: 'l2',
          kind: 'material',
          title: 'Смеситель',
          qty: 1,
          unit: 'шт',
          unitPriceTenge: 6000,
          lineTotalTenge: 6000,
          position: 1,
        ),
      ],
    );
    a.estimateData = [estimate];
    final assigned = Order(
      id: 'o25',
      status: OrderStatus.inProgress,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'estimate_detail', EstimateDetailScreen(api: a, order: assigned, estimate: estimate));
  });

  testWidgets('capture confirm sheet', skip: !shotsEnabled, (t) async {
    final pending = Order(
      id: 'o19',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(
      t,
      'confirm_sheet',
      OrderScreen(order: pending, api: captureOrdersApi()),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-confirm')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture execution progress', skip: !shotsEnabled, (t) async {
    final base = captureOrdersApi();
    final a = WorkFake(base.orders)
      ..team = base.team
      ..statsById['sp1'] = const SpecialistStats(specialistId: 'sp1', completedOrders: 124, activeOrders: 1, publishedReviews: 126, ratingAvg: 4.9)
      ..stages = [
        WorkStage(id: 's1', position: 1, title: 'Выезд на адрес', status: StageStatus.done, doneAt: CityTime.now().copyWith(hour: 15, minute: 0)),
        WorkStage(id: 's2', position: 2, title: 'Диагностика', status: StageStatus.done, doneAt: CityTime.now().copyWith(hour: 15, minute: 20)),
        const WorkStage(id: 's3', position: 3, title: 'Выполнение работ', status: StageStatus.inProgress),
        const WorkStage(id: 's4', position: 4, title: 'Завершение и фотоотчёт', status: StageStatus.pending),
      ]
      ..note = const MasterNote(comment: 'Замена смесителя, проверка герметичности.', byBusiness: false);
    final now = CityTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: now.copyWith(hour: 14, minute: 20)),
      OrderEvent(
        action: 'confirm',
        fromStatus: 'pending',
        toStatus: 'confirmed',
        actorRole: 'business',
        at: now.copyWith(hour: 14, minute: 32),
      ),
      OrderEvent(
        action: 'assign',
        fromStatus: 'confirmed',
        toStatus: 'assigned',
        actorRole: 'business',
        at: now.copyWith(hour: 14, minute: 36),
      ),
      OrderEvent(
        action: 'accept',
        fromStatus: 'assigned',
        toStatus: 'accepted',
        actorRole: 'pro',
        at: now.copyWith(hour: 15, minute: 0),
      ),
      OrderEvent(action: 'start', fromStatus: 'arrived', toStatus: 'in_progress', actorRole: 'pro', at: now.copyWith(hour: 15, minute: 0)),
    ];
    a.photoList = const [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048), OrderPhoto(id: 'p2', kind: 'after', sizeBytes: 4096)];
    final assigned = Order(
      id: 'o24',
      status: OrderStatus.inProgress,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      note: 'Замена смесителя, проверка герметичности.',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      customerName: 'Ануар М.',
    );
    await captureScreen(t, 'execution', OrderScreen(order: assigned, api: a));
    await captureScreen(
      t,
      'execution_more',
      OrderScreen(order: assigned, api: a),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).first, const Offset(0, -520));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture cancelled order', skip: !shotsEnabled, (t) async {
    final cancelled = Order(
      id: 'o30',
      status: OrderStatus.cancelled,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      note: 'Замена смесителя, проверка герметичности.',
      serviceId: 's1',
      specialistId: 'sp1',
      specialistName: 'Ерлан К.',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      cancelledBy: 'consumer',
      cancelReasonCategory: 'changed_plans',
    );
    final now = CityTime.now();
    DateTime at(int h, int m) => DateTime(now.year, now.month, now.day, h, m);
    final a = captureOrdersApi()
      ..eventData = [
        OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: at(14, 20)),
        OrderEvent(action: 'confirm', fromStatus: 'pending', toStatus: 'confirmed', actorRole: 'business', at: at(14, 32)),
        OrderEvent(action: 'assign', fromStatus: 'confirmed', toStatus: 'assigned', actorRole: 'business', at: at(14, 36)),
        OrderEvent(action: 'cancel', fromStatus: 'assigned', toStatus: 'cancelled', actorRole: 'consumer', at: at(15, 8)),
      ]
      ..estimateData = const [
        OrderEstimate(id: 'e30', extra: false, title: 'Замена смесителя', amountTenge: 18000, status: EstimateStatus.approved),
      ];
    await captureScreen(t, 'cancelled', OrderScreen(order: cancelled, api: a));
  });

  testWidgets('capture dispute detail', skip: !shotsEnabled, (t) async {
    final a = captureOrdersApi();
    final now = CityTime.now().copyWith(second: 0, millisecond: 0, microsecond: 0);
    a.disputeThreads['o32:d1'] = [
      ThreadMessage(
        id: 'm1',
        authorRole: 'consumer',
        body: 'Смеситель начал протекать после замены, под раковиной лужа.',
        photos: [ThreadPhoto(id: 'tp1', contentType: 'image/jpeg', sizeBytes: 4096, status: 'uploaded', createdAt: now)],
        createdAt: now.copyWith(hour: 14, minute: 20),
      ),
      ThreadMessage(
        id: 'm2',
        authorRole: 'business',
        body: 'Готовы выехать повторно и устранить протечку по гарантии.',
        photos: const [],
        createdAt: now.copyWith(hour: 14, minute: 48),
      ),
    ];
    await captureScreen(
      t,
      'dispute_detail',
      DisputeDetailScreen(
        api: a,
        bookingId: 'o32',
        disputeId: 'd1',
        orderNumber: 'HS-45829',
        serviceTitle: 'Замена смесителя',
        priceLabel: '18 000 ₸',
        reason: 'quality',
        description: 'Протечка после замены смесителя',
        status: DisputeStatus.open,
        createdAt: now.copyWith(hour: 14, minute: 20),
      ),
    );
  });

  testWidgets('capture order photos', skip: !shotsEnabled, (t) async {
    final a = WorkFake(captureOrdersApi().orders)
      ..note = const MasterNote(comment: 'Смеситель заменён, протечек нет.', byBusiness: false);
    final now = CityTime.now();
    a.photoList = [
      for (var i = 0; i < 3; i++) OrderPhoto(id: 'b$i', kind: 'before', sizeBytes: 2048),
      for (var i = 0; i < 4; i++) OrderPhoto(id: 'a$i', kind: 'after', sizeBytes: 4096),
    ];
    final done = Order(
      id: 'o27',
      status: OrderStatus.completed,
      serviceTitle: 'Замена смесителя',
      slot: now.copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 3,
      serviceId: 's1',
      specialistId: 'sp1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    await captureScreen(t, 'order_photos', OrderPhotosScreen(api: a, order: done));
  });

  testWidgets('capture order accepted', skip: !shotsEnabled, (t) async {
    final confirmed = Order(
      id: 'o20',
      status: OrderStatus.confirmed,
      serviceTitle: 'Замена смесителя',
      slot: CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 2,
      serviceId: 's1',
      orderNumber: 'HS-45829',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
      customerName: 'Ануар М.',
    );
    await captureScreen(t, 'order_accepted', OrderAcceptedScreen(order: confirmed, onAssign: () async {}, onCall: () async {}));
  });

  testWidgets('capture today', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'today', TodayScreen(api: captureOrdersApi(), now: DateTime(2026, 12, 14, 12)));
  });
}
