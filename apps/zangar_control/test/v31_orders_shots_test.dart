import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/order_actions/order_actions_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/ui/control_theme.dart';
import 'package:zangar_control/ui/order_detail_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'ops_screens_test.dart' show FakeFinance;
import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// V3.1 captures of the orders list, map, order card and action dialogs (Figma 127:246210 … 127:248829), synthetic data.
const _desk = Size(1440, 900);
const _phone = Size(390, 844);

final _day = DateTime(2026, 12, 30);

ControlOrder _order(int i) {
  final r = _rows[i];
  return ControlOrder(
    id: r.id,
    status: r.status,
    serviceTitle: r.serviceTitle,
    partnerName: r.partnerName,
    specialistName: r.specialistName,
    slot: r.slot,
    street: r.street!,
    apartment: r.apartment!,
    createdAt: r.createdAt,
    orderNumber: r.orderNumber!,
    priceType: 'fixed',
    priceFrom: r.priceFrom,
    currency: 'KZT',
    city: 'almaty',
    latitude: 43.2366 + i * 0.004,
    longitude: 76.9251 + i * 0.004,
    paymentIntentId: 'pay-1',
    slotMinutes: 60,
  );
}

OrderRowDto _row(int i, String service, String partner, String client, String? specialist, String status, int day, int hour, int price, {bool problem = false}) =>
    OrderRowDto(
      id: 'o$i',
      orderNumber: 'Z-10${1042 + i}',
      status: status,
      serviceTitle: service,
      partnerName: partner,
      clientSubject: 'sub-$i',
      clientName: client,
      specialistName: specialist,
      slot: DateTime(2026, 12, day, hour),
      createdAt: _day.subtract(const Duration(days: 1)),
      street: 'ул. Абая, 24',
      apartment: '18',
      city: 'Алматы',
      priceFrom: price,
      currency: 'KZT',
      problem: problem,
      problemReason: problem ? 'overdue' : null,
    );

final _rows = [
  _row(0, 'Замена смесителя', 'СанТехПро', 'Алия Н.', 'Ерлан С.', 'accepted', 30, 14, 9500, problem: true),
  _row(1, 'Генеральная уборка', 'Чисто Дом', 'Дана М.', 'Айгерим К.', 'en_route', 30, 15, 24000),
  _row(2, 'Замена розетки', 'ЭлектроДом', 'Марат Т.', 'Нурлан Б.', 'in_progress', 30, 16, 4000),
  _row(3, 'Чистка кондиционера', 'КлиматСервис', 'Тимур Б.', null, 'confirmed', 31, 10, 12000),
  _row(4, 'Сборка шкафа-купе', 'МебельСервис', 'Жанна С.', 'Ерлан С.', 'completed', 29, 11, 12000),
  _row(5, 'Уборка квартиры', 'Чисто Дом', 'Ерболат Н.', null, 'cancelled', 29, 18, 14000),
  _row(6, 'Мелкий ремонт', 'Дом Мастер', 'Алия Н.', 'Ерлан С.', 'completed', 29, 12, 9500),
  _row(7, 'Замена смесителя', 'СанТехПро', 'Сауле А.', 'Ерлан С.', 'completed', 28, 14, 8000),
];

class _Page implements OrdersPageApi, OrderExtrasApi {
  @override
  Future<OrderRowsPage> page({String? status, String? city, String? offerId, String? specialistId, DateTime? from, DateTime? to, bool? problem, String query = '', int page = 1, int size = 20, String? group}) async {
    final items = [
      for (final r in _rows)
        if (problem != true || r.problem || r.status == 'cancelled') r,
    ];
    return OrderRowsPage(
      page: page,
      size: size,
      total: problem == true ? items.length : 312,
      problems: 4,
      items: items,
      summary: const OrderSummaryCounts(all: 312, created: 12, assigned: 29, inWork: 14, completed: 236, cancelled: 21, problems: 4, completedToday: 9, cancelledToday: 1),
    );
  }

  @override
  Future<OrderExtras> extras(String orderId) async => const OrderExtras(
    note: 'Домофон не работает, позвоните за 10 минут.',
    clientName: 'Алия Н.',
    specialistRating: 4.7,
    specialistReviews: 31,
  );
}

class _Actions implements OrderActionsApi {
  @override
  Future<OrderActionResult> cancel(String orderId, {required String idempotencyKey, required String category, required String reason}) async =>
      (orderId: orderId, action: 'cancel', status: 'cancelled', slotStart: null, replayed: false);

  @override
  Future<OrderActionResult> reschedule(String orderId, {required String idempotencyKey, required DateTime slot, required String reason}) async =>
      (orderId: orderId, action: 'reschedule', status: 'accepted', slotStart: slot.toIso8601String(), replayed: false);

  @override
  Future<CommunicationFeed> communications(String orderId) async => (
    truncated: false,
    items: [
      (kind: 'order_event', at: DateTime(2026, 12, 30, 11, 20), actorRole: 'pro', action: 'accept', text: null),
      (kind: 'call_request', at: DateTime(2026, 12, 30, 14, 12), actorRole: 'control', action: 'call_requested', text: null),
      (kind: 'support_message', at: DateTime(2026, 12, 30, 14, 20), actorRole: 'control', action: 'support', text: 'Мастер не выходит на связь'),
      (kind: 'internal_note', at: DateTime(2026, 12, 30, 14, 20), actorRole: 'control', action: 'note', text: 'Звонили в компанию, ждём ответ.'),
    ],
  );

  @override
  Future<CommunicationItem> addNote(String orderId, String body) async =>
      (kind: 'internal_note', at: DateTime(2026, 12, 30, 15), actorRole: 'control', action: 'note', text: body);
}

class _Orders extends FakeOrders implements OrderActionsProvider {
  _Orders() {
    estimatesData = [
      ControlEstimate(
        id: 'e1', kind: 'estimate', title: 'Смета', amountTenge: 8000, status: 'proposed', createdAt: DateTime(2026, 12, 30, 12),
        lines: const [
          ControlEstimateLine(id: 'l1', kind: 'service', title: 'Демонтаж старого смесителя', qty: 1, unit: 'шт', unitPriceTenge: 2000, lineTotalTenge: 2000),
          ControlEstimateLine(id: 'l2', kind: 'service', title: 'Установка смесителя', qty: 1, unit: 'шт', unitPriceTenge: 6000, lineTotalTenge: 6000),
        ],
      ),
      ControlEstimate(
        id: 'e2', kind: 'extra', title: 'Доп. работы', amountTenge: 1500, status: 'proposed', createdAt: DateTime(2026, 12, 30, 13),
        lines: const [
          ControlEstimateLine(id: 'l3', kind: 'service', title: 'Замена гибкой подводки', qty: 1, unit: 'шт', unitPriceTenge: 1500, lineTotalTenge: 1500),
          ControlEstimateLine(id: 'l4', kind: 'material', title: 'Гибкая подводка 60 см', qty: 1, unit: 'шт', unitPriceTenge: 0, lineTotalTenge: 0),
        ],
      ),
    ];
  }

  @override
  OrderActionsApi? get actions => _Actions();

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async => [for (var i = 0; i < _rows.length; i++) _order(i)];

  @override
  Future<List<AuditEvent>> events(String id) async => [
    AuditEvent(action: 'create', actorRole: 'consumer', toStatus: 'pending', at: DateTime(2026, 12, 29, 16, 40)),
    AuditEvent(action: 'confirm', actorRole: 'partner', toStatus: 'confirmed', at: DateTime(2026, 12, 29, 16, 52)),
    AuditEvent(action: 'assign', actorRole: 'partner', toStatus: 'assigned', at: DateTime(2026, 12, 29, 17, 5)),
    AuditEvent(action: 'accept', actorRole: 'pro', toStatus: 'accepted', at: DateTime(2026, 12, 30, 11, 20)),
  ];

  @override
  Future<List<ControlPhoto>> photos(String id) async => const [
    ControlPhoto(id: 'p1', kind: 'before', sizeBytes: 204800),
    ControlPhoto(id: 'p2', kind: 'before', sizeBytes: 189000),
  ];
}

Widget _shell() {
  final access = makeAccess();
  access.load();
  return ControlBackends(
    ordersPage: _Page(),
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: FakeCatalog(),
        orders: _Orders(),
        access: access,
        settings: AppSettings(),
        onSignOut: () {},
      ),
    ),
  );
}

Widget _card() {
  final access = makeAccess();
  access.load();
  return ListenableBuilder(
    listenable: access,
    builder: (context, _) => AccessScope(
      access: access,
      child: OrderDetailScreen(
        order: _order(0),
        api: _Orders(),
        extrasApi: _Page(),
        finance: FakeFinance()..mode = 'direct',
      ),
    ),
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    if (find.byKey(const Key('tab-more')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
    }
  }
  await t.ensureVisible(finder);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(finder);
  // The map never settles.
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final (name, size, mode, steps) in <(String, Size, ThemeMode, List<String>)>[
    ('list', _desk, ThemeMode.light, ['tab-orders']),
    ('list-panel', _desk, ThemeMode.light, ['tab-orders', 'order-o0']),
    ('list-dark', _desk, ThemeMode.dark, ['tab-orders', 'order-o0']),
    ('phone', _phone, ThemeMode.light, ['tab-orders']),
    ('problems', _desk, ThemeMode.light, ['tab-orders', 'seg-problems']),
    ('map', _desk, ThemeMode.light, ['tab-orders', 'ord-view-map']),
    ('map-phone', _phone, ThemeMode.light, ['tab-orders', 'ord-view-map']),
  ]) {
    testWidgets('capture v31 orders $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, name, _shell(), logical: size, mode: mode, settle: (t) async {
        await t.pumpAndSettle();
        for (final key in steps) {
          await _tap(t, key);
        }
      });
    });
  }

  for (final (name, size, mode, steps) in <(String, Size, ThemeMode, List<String>)>[
    ('overview', _desk, ThemeMode.light, []),
    ('overview-dark', _desk, ThemeMode.dark, []),
    ('overview-phone', _phone, ThemeMode.light, []),
    ('estimate', _desk, ThemeMode.light, ['tab-estimate']),
    ('performer', _desk, ThemeMode.light, ['tab-specialist']),
    ('photos', _desk, ThemeMode.light, ['tab-photos']),
    ('comms', _desk, ThemeMode.light, ['tab-messages']),
    ('statuses', _desk, ThemeMode.light, ['tab-statuses']),
    ('payment', _desk, ThemeMode.light, ['tab-payment']),
    ('payment-phone', _phone, ThemeMode.light, ['tab-payment']),
    ('cancel', _desk, ThemeMode.light, ['order-cancel']),
    ('resched', _desk, ThemeMode.light, ['order-reschedule']),
    ('cancel-phone', _phone, ThemeMode.light, ['order-cancel']),
    ('refund', _desk, ThemeMode.light, ['tab-payment', 'order-pay-refund']),
  ]) {
    testWidgets('capture v31 order $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, name, _card(), logical: size, mode: mode, settle: (t) async {
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        for (final key in steps) {
          if (key == 'order-pay-refund' && find.byKey(Key(key)).evaluate().isEmpty) break;
          await _tap(t, key);
        }
      });
    });
  }
}
