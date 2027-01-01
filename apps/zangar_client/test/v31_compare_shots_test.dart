// V3.1 captures of the screens that were only recoloured before: payments, estimate, order history sections, services
// hub, direction closed, contact sheet, address map (synthetic data, opt-in: see test/support/shot.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/orders/orders_models.dart';
import 'package:zangar_client/orders/work_report.dart';
import 'package:zangar_client/payments/payment_detail_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/ui/client_theme.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'direction_closed_test.dart' show ClosedBackend;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support/direct_payments_server.dart';
import 'support/shot.dart';

const _size = Size(390, 844);

const _lines = [
  EstimateLineData(id: 'l1', title: 'Замена смесителя', amount: 8000, status: 'proposed', note: null, extra: false),
  EstimateLineData(id: 'l2', title: 'Замена подводки', amount: 1500, status: 'proposed', note: null, extra: true),
];

void main() {
  Future<GlobalKey> pumpScreen(WidgetTester t, Widget screen) async {
    await loadShotFonts();
    t.view.physicalSize = _size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    phoneChrome(t);
    final key = GlobalKey();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: clientTheme(Brightness.light),
        darkTheme: clientTheme(Brightness.dark),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    ));
    await t.pumpAndSettle();
    return key;
  }

  testWidgets('payment captures', skip: !shotsEnabled, (t) async {
    final s = DirectPaymentsServer()
      ..amount = 9500
      ..partner = 'Мастер Дом'
      ..methods = [
        {'kind': 'kaspi_qr', 'instructions': 'QR-код покажет мастер. Получатель: ТОО «Мастер Дом».'},
        {'kind': 'cash', 'instructions': null},
        {'kind': 'card_pos', 'instructions': null},
        {'kind': 'remote', 'instructions': null},
      ];
    Widget pay() => PaymentScreen(api: s.backend, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 9500, serviceTitle: 'Замена смесителя', serviceCategory: 'Сантехника', slotLabel: 'Ср 30 дек, 14:00', streetLabel: 'ул. Абая, 24, кв. 18');
    var key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-choose');
    s.payment = s.intent('created', method: 'kaspi_qr');
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-chosen');
    await t.tap(find.byKey(const Key('pay-partner-instructions')));
    await t.pumpAndSettle();
    await shotOf(t, key, 'pay-instructions');
    await t.tapAt(const Offset(10, 60));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pay-claim')));
    await t.pumpAndSettle();
    await shotOf(t, key, 'pay-claim');
    s.payment = s.intent('created', method: 'kaspi_qr', extra: {'rejectionReason': 'платёж не найден'});
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-rejected');
    s.payment = s.intent('processing', method: 'kaspi_qr');
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-awaiting');
    s.payment = s.intent('succeeded');
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-confirmed');
    s
      ..payment = s.intent('succeeded', extra: {'openReturns': 1})
      ..returns = [s.returnOf('sent')]
      ..history = [
        {'type': 'payment.claimed', 'at': '2026-12-12T10:05:00+05:00', 'actorRole': 'consumer', 'amountTenge': 9500, 'reason': null},
        {'type': 'payment.confirmed', 'at': '2026-12-12T11:00:00+05:00', 'actorRole': 'business', 'amountTenge': 9500, 'reason': null},
      ];
    key = await pumpScreen(t, PaymentDetailScreen(api: s.backend, intentId: 'i1'));
    await shotOf(t, key, 'pay-detail');
    s
      ..payment = s.intent('created', method: 'kaspi_qr', extra: {'rejectionReason': 'платёж не найден'})
      ..returns = []
      ..history = [
        {'type': 'payment.claimed', 'at': '2026-12-12T10:05:00+05:00', 'actorRole': 'consumer', 'amountTenge': 9500, 'reason': null},
        {'type': 'payment.rejected', 'at': '2026-12-12T10:40:00+05:00', 'actorRole': 'business', 'amountTenge': 9500, 'reason': 'платёж не найден'},
      ];
    key = await pumpScreen(t, PaymentDetailScreen(api: s.backend, intentId: 'i1', payScreen: (_) => const SizedBox()));
    await shotOf(t, key, 'pay-detail-rejected');
    s
      ..mode = 'online'
      ..payment = null
      ..returns = [];
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-online');
    s.payment = s.intent('succeeded', mode: 'online');
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-online-ok');
    s.payment = s.intent('failed', mode: 'online');
    key = await pumpScreen(t, pay());
    await shotOf(t, key, 'pay-online-failed');
  });

  testWidgets('direction closed capture', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    await signedIn(t, ClosedBackend(), openServices: false, size: _size, wrap: (app) => RepaintBoundary(key: key, child: app));
    await shotOf(t, key, 'direction-closed');
  });

  testWidgets('order section captures', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    phoneChrome(t);
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder('a1', number: 'Z-100043', status: BookingStatus.enRoute, master: 'Ерлан Садыков', title: 'Замена розеток', events: ['create', 'confirm', 'assign', 'depart']),
      FakeOrder('e1', number: 'Z-100044', status: BookingStatus.inProgress, master: 'Ерлан Садыков', title: 'Замена смесителя', events: ['create', 'confirm', 'estimate_proposed'])..estimateLines = _lines,
      FakeOrder('d1', number: 'Z-100045', status: BookingStatus.inProgress, master: 'Ерлан Садыков', title: 'Замена смесителя')
        ..estimateLines = [for (final l in _lines) EstimateLineData(id: l.id, title: l.title, amount: l.amount, status: 'approved', note: null, extra: l.extra)],
    ])
      ..report = const WorkReport(stages: [WorkStage(title: 'Диагностика', status: 'done'), WorkStage(title: 'Замена смесителя', status: 'in_progress'), WorkStage(title: 'Проверка', status: 'pending')], comment: 'Заменил подводку, проверил соединения.');
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, size: _size, orders: orders, wrap: (app) => RepaintBoundary(key: key, child: app));
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await tapKey(t, 'order-card-e1');
    final list = find.descendant(of: find.byKey(const Key('order-history')), matching: find.byType(Scrollable)).first;
    for (var i = 1; i <= 3; i++) {
      await t.drag(list, const Offset(0, -500));
      await t.pumpAndSettle();
      await shotOf(t, key, 'history-scroll$i');
    }
    await t.drag(list, const Offset(0, 3000));
    await t.pumpAndSettle();
    await tapKey(t, 'history-contact');
    await shotOf(t, key, 'contact-sheet');
    await t.binding.handlePopRoute();
    await pause(t);
    await tapKey(t, 'history-estimate');
    await shotOf(t, key, 'estimate');
    for (var i = 0; i < 2; i++) {
      await tapKey(t, 'checkout-back');
    }
    await tapKey(t, 'order-card-d1');
    await t.scrollUntilVisible(find.byKey(const Key('doc-estimate')), 250, scrollable: list);
    await tapKey(t, 'doc-estimate');
    await shotOf(t, key, 'estimate-document');
  });
}
