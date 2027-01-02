import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'ui_test.dart' show FakeApi;
import 'support_test.dart' show FakeSupport;

class FakeOrders implements ControlOrdersApi, LedgerApi {
  @override
  Future<Map<String,int>> ledgerTotals() async => {
    'gmvTenge': 17000, 'retainedTenge': 15000, 'payableTenge': 14250,
    'commissionTenge': 750, 'refundsTenge': 2000,
  };

  final calls = <String>[];
  final viewed = <String>[];
  final extra = <ControlOrder>[];

  static final order = ControlOrder(
    id: 'o1',
    status: 'completed',
    serviceTitle: 'Электрик',
    partnerName: 'Мастер ТОО',
    specialistName: 'Ерлан',
    slot: DateTime(2026, 12, 8, 10),
    street: 'Абая 10',
    apartment: '25',
    createdAt: DateTime(2026, 12, 7, 9),
  );

  /// Same order carrying the customer point: the detail screen shows the KUNDE map for it.
  static final orderWithPoint = ControlOrder(
    id: 'o2',
    status: 'accepted',
    serviceTitle: 'Электрик',
    partnerName: 'Мастер ТОО',
    specialistName: 'Ерлан',
    slot: DateTime(2026, 12, 8, 10),
    street: 'Абая 10',
    apartment: '25',
    createdAt: DateTime(2026, 12, 7, 9),
    latitude: 43.2366,
    longitude: 76.9251,
    specialistId: 'sp2',
    paymentIntentId: 'pay-1',
    city: 'almaty',
    categoryId: 'c1',
    priceFrom: 12000,
    currency: 'KZT',
  );

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async {
    if (specialistId != null) {
      calls.add('specialist:$specialistId');
      return [for (final o in [order, ...extra]) if (o.specialistId == specialistId && (status == null || status == o.status)) o];
    }
    calls.add('list:${status ?? 'all'}');
    if (status == null) return [order, ...extra];
    return status == 'completed' ? [order] : [];
  }

  @override
  Future<List<AuditEvent>> events(String id) async => [
    AuditEvent(
      action: 'create',
      actorRole: 'consumer',
      toStatus: 'pending',
      at: DateTime(2026, 12, 7, 9),
    ),
    AuditEvent(
      action: 'complete',
      actorRole: 'pro',
      fromStatus: 'in_progress',
      toStatus: 'completed',
      at: DateTime(2026, 12, 8, 12),
    ),
  ];

  @override
  Future<List<ControlPhoto>> photos(String id) async => const [
    ControlPhoto(id: 'p1', kind: 'after', sizeBytes: 2048),
  ];

  var estimatesData = <ControlEstimate>[];

  @override
  Future<List<ControlEstimate>> estimates(String id) async => List.of(estimatesData);

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    viewed.add(photoId);
    throw StateError('storage off');
  }

  var paymentItems = <ControlPayment>[
    ControlPayment(
      intentId: 'pay-1',
      orderId: 'o2',
      orderNumber: 'Z-1001',
      serviceTitle: 'Электрик',
      partnerName: 'Мастер ТОО',
      status: 'succeeded',
      provider: 'mock',
      amountTenge: 12000,
      commissionTenge: 600,
      refundedTenge: 0,
      createdAt: DateTime(2026, 12, 8, 12),
    ),
    ControlPayment(
      intentId: 'pay-2',
      orderId: 'o3',
      orderNumber: 'Z-1002',
      serviceTitle: 'Сантехника',
      partnerName: 'CleanHome',
      status: 'partially_refunded',
      provider: 'mock',
      amountTenge: 5000,
      commissionTenge: 250,
      refundedTenge: 2000,
      createdAt: DateTime(2026, 12, 9, 10),
    ),
  ];

  @override
  Future<List<ControlPayment>> payments() async {
    calls.add('payments');
    return List.of(paymentItems);
  }

  var payoutItems = <ControlPayout>[
    ControlPayout(
      partnerId: 'p1',
      partnerName: 'Мастер ТОО',
      payableTenge: 11400,
      clawbackTenge: 0,
      netTenge: 11400,
      legs: 1,
      lastAt: DateTime(2026, 12, 8, 12),
    ),
    ControlPayout(
      partnerId: 'p2',
      partnerName: 'CleanHome',
      payableTenge: 4750,
      clawbackTenge: 2000,
      netTenge: 2750,
      legs: 2,
      lastAt: DateTime(2026, 12, 9, 10),
    ),
  ];

  @override
  Future<List<ControlPayout>> payouts() async => List.of(payoutItems);

  @override
  Future<List<PayoutLeg>> payoutLegs(String partnerId) async {
    calls.add('payoutLegs:$partnerId');
    return [
      PayoutLeg(kind: 'partner_payable', amountTenge: partnerId == 'p1' ? 11400 : 4750, provider: 'mock', createdAt: DateTime(2026, 12, 9, 10), orderNumber: 'Z-1002'),
    ];
  }

  @override
  Future<SystemStatus> systemStatus() async => SystemStatus(
        service: 'home-services',
        status: 'UP',
        database: 'UP',
        checkedAt: DateTime(2026, 12, 15, 20, 0),
        paymentsProvider: 'mock',
        commissionBps: 500,
      );

  @override
  Future<OrderSettlement> settlement(String intentId) async {
    calls.add('settlement:$intentId');
    return OrderSettlement(
      status: 'succeeded',
      provider: 'mock',
      amountTenge: 12000,
      commissionTenge: 600,
      refundedTenge: 0,
      partnerPayableTenge: 11400,
      platformCommissionTenge: 600,
      entries: [
        SettlementEntry(kind: 'partner_payable', amountTenge: 11400, provider: 'mock', createdAt: DateTime(2026, 12, 8, 12)),
        SettlementEntry(kind: 'platform_commission', amountTenge: 600, provider: 'mock', createdAt: DateTime(2026, 12, 8, 12)),
      ],
    );
  }
}

void main() {
  test('order filters are optional and encoded independently', () async {
    final requests = <Uri>[];
    final api = HttpControlOrdersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        requests.add(build().url);
        return http.Response('[]', 200);
      },
    );
    await api.list();
    await api.list(status: 'completed', specialistId: 'id&status=accepted');
    expect(requests.first.toString(), 'https://hs.test/api/v1/control/booking-requests');
    expect(requests.last.queryParameters, {'status': 'completed', 'specialistId': 'id&status=accepted'});
  });

  testWidgets(
    'orders: list from the server, status filter, history and photos of an order',
    (t) async {
      t.view.physicalSize = const Size(800, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      final orders = FakeOrders();
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: ControlShell(
            api: FakeApi([]),
            partners: FakePartners(),
            support: FakeSupport(),
            orders: orders,
            settings: AppSettings(),
            onSignOut: () {},
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-orders')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
      expect(find.text('Мастер ТОО · 08.12.2026, 10:00'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('seg-completed')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('seg-completed')));
      await t.pumpAndSettle();
      // First list:all is the dashboard overview fetch, second is this screen;
      // segments filter client-side over the fetched list (no refetch).
      expect(orders.calls, ['list:all', 'list:all']);
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('seg-scheduled')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('seg-scheduled')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('orders-empty')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('seg-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('seg-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('order-o1')));
      await t.pumpAndSettle();
      // On a phone the statuses sit behind «more».
      if (find.byKey(const Key('tab-rest')).evaluate().isNotEmpty) {
        await t.ensureVisible(find.byKey(const Key('tab-rest')));
        await t.tap(find.byKey(const Key('tab-rest')));
        await t.pumpAndSettle();
      } else {
        await t.ensureVisible(find.byKey(const Key('tab-statuses')));
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('tab-statuses')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('event-1')), findsOneWidget);
      expect(find.textContaining('Создан · '), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('tab-photos')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-photos')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('evidence-p1')));
      await t.tap(find.byKey(const Key('evidence-p1')));
      await t.pumpAndSettle();
      expect(orders.viewed, ['p1']);
      expect(find.text('Не удалось открыть фото.'), findsOneWidget);
    },
  );

  testWidgets(
    'order detail: the KUNDE map shows when the order carries a point',
    (t) async {
      t.view.physicalSize = const Size(1600, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      final orders = FakeOrders();
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: OrderDetailScreen(
            order: FakeOrders.orderWithPoint,
            api: orders,
          ),
        ),
      );
      // The native MapLibre view never settles in a widget test (style loading keeps scheduling frames),
      // so pump a bounded number of frames instead of pumpAndSettle (same pattern as Pro workspace tests).
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('order-map')), findsOneWidget);
    },
  );

  test(
    'list maps the customer point when the server sends coordinates',
    () async {
      final api = HttpControlOrdersApi(
        baseUrl: 'https://hs.test',
        send: (_) async => http.Response(
          '[{"id":"o1","status":"accepted","serviceTitle":"Электрик","partnerName":"Мастер ТОО","specialistName":null,'
          '"slot":"2026-12-08T10:00:00+05:00","street":"Абая 10","apartment":"25","createdAt":"2026-12-07T09:00:00+05:00",'
          '"latitude":43.2366,"longitude":76.9251}]',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      final orders = await api.list();
      expect(orders.single.latitude, 43.2366);
      expect(orders.single.longitude, 76.9251);
      expect(orders.single.hasMapPoint, isTrue);
    },
  );

  testWidgets(
    'problems filter keeps only non-terminal orders with a passed slot; summary shows status counts',
    (t) async {
      t.view.physicalSize = const Size(800, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      final now = CityTime.now();
      final orders = FakeOrders()
        ..extra.add(
          ControlOrder(
            id: 'o9',
            status: 'pending',
            serviceTitle: 'Сантехника',
            partnerName: 'Мастер ТОО',
            specialistName: null,
            slot: now.subtract(const Duration(days: 1)),
            street: 'Абая 11',
            apartment: '26',
            createdAt: now.subtract(const Duration(days: 2)),
          ),
        );
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: OrdersScreen(api: orders),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('orders-filters-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kpi-problems')), findsOneWidget);
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
      expect(find.byKey(const Key('order-o9')), findsOneWidget);

      await t.ensureVisible(find.byKey(const Key('seg-problems')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('seg-problems')));
      await t.pumpAndSettle();
      // Completed orders are excluded even though the slot passed long ago.
      expect(find.byKey(const Key('order-o9')), findsOneWidget);
      expect(find.byKey(const Key('order-o1')), findsNothing);
      expect(orders.calls, ['list:all']);
    },
  );

  testWidgets('map view: markers only for orders with a point, list below opens detail', (t) async {
    t.view.physicalSize = const Size(1600, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final orders = FakeOrders()..extra.add(FakeOrders.orderWithPoint);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrdersScreen(api: orders),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ord-view-map')));
    // Map tiles keep animating: settle with finite pumps.
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('ord-map-view')), findsOneWidget);
    expect(find.byKey(const Key('ord-map-item-o2')), findsOneWidget);
    expect(find.byKey(const Key('ord-map-item-o1')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('ord-map-item-o2')));
    await t.pump();
    await t.tap(find.byKey(const Key('ord-map-item-o2')));
    // The detail map keeps tile animations running: settle with finite pumps.
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('order-map')), findsOneWidget);

    // Payment tab (slot 048): server settlement of the order's intent.
    await t.ensureVisible(find.byKey(const Key('tab-payment')));
    await t.pump();
    await t.tap(find.byKey(const Key('tab-payment')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('pay-summary')), findsOneWidget);
    expect(find.text('12 000 ₸'), findsWidgets);
    expect(orders.calls, contains('settlement:pay-1'));
  });
}
