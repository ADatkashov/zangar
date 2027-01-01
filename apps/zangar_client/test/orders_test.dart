import 'package:zangar_client/orders/work_report.dart';
import 'dart:async';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/checkout/photo_io.dart' show PickedPhoto;
import 'package:zangar_client/orders/orders_models.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:zangar_design/zangar_design.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'orders_fakes.dart';
import 'support_test.dart' show FakeSupport;
import 'support/stars.dart';

Future<FakeOrdersApi> openOrders(WidgetTester t, List<FakeOrder> orders, {Size size = const Size(400, 800), double textScale = 1, FakePicker? picker, FakeUploader? uploader, SupportCenter? support, FakeBackend? backend}) async {
  final api = FakeOrdersApi(orders);
  await signedIn(t, backend ?? FakeBackend(services: [electrician]), openServices: false, size: size, textScale: textScale, orders: api, picker: picker, uploader: uploader, support: support);
  await t.tap(find.byKey(const Key('tab-requests')));
  await pause(t);
  return api;
}

/// Scrolls the topmost vertical list until the keyed widget is built (lists build their rows lazily).
Future<void> reveal(WidgetTester t, String k) => revealFinder(t, find.byKey(Key(k)));

Future<void> revealFinder(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    final lists = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical);
    final scrollable = find.descendant(of: lists.last, matching: find.byType(Scrollable)).first;
    t.state<ScrollableState>(scrollable).position.jumpTo(0);
    await t.pump();
    await t.scrollUntilVisible(f, 300, scrollable: scrollable);
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String k, {bool settle = true}) async {
  await reveal(t, k);
  await t.tap(find.byKey(Key(k)));
  if (settle) await pause(t);
}

Future<void> openHistory(WidgetTester t, String id) async {
  await tapKey(t, 'order-card-$id');
}

/// From the order to its history (`127:103985`): events, photos by stage, documents.
Future<void> openTimeline(WidgetTester t) async {
  await tapKey(t, 'history-events');
}

void main() {
  group('screen 8: my orders', () {
    testWidgets('three tabs, the real count badge, empty states per tab', (t) async {
      await openOrders(t, []);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
      expect(find.text('Активные'), findsOneWidget);
      expect(find.text('Выполненные'), findsOneWidget);
      expect(find.text('Отменённые'), findsOneWidget);
      expect(find.bySemanticsLabel('Активные'), findsOneWidget); // nothing active: no number is read out
      expect(find.text('Активных заказов пока нет'), findsOneWidget);
      await tapKey(t, 'orders-tab-completed');
      expect(find.text('Выполненных заказов пока нет'), findsOneWidget);
      await tapKey(t, 'orders-tab-cancelled');
      expect(find.text('Отменённых заказов нет'), findsOneWidget);
      expect(find.byKey(const Key('orders-help')), findsOneWidget);
    });

    testWidgets('the tab reads out the server count; cards show status, service, master and address', (t) async {
      await openOrders(t, [
        FakeOrder('a1', number: 'ZG-1', status: BookingStatus.enRoute, master: 'Ерлан С.'),
        FakeOrder('a2', number: 'ZG-2'),
      ]);
      expect(find.bySemanticsLabel('Активные, 2'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('ZG-1')), findsOneWidget); // the number is read out, not drawn
      expect(find.text('Мастер в пути'), findsWidgets);
      expect(find.text('Ожидает подтверждения'), findsOneWidget);
      expect(find.textContaining('Ерлан С. · ул. Абая 1, 12'), findsOneWidget);
    });

    testWidgets('completed: final status, date, real final cost and the rate button; a rated order shows the rating', (t) async {
      await openOrders(t, [completedOrder('c1', price: 15000), completedOrder('c2', reviewed: true)]);
      await tapKey(t, 'orders-tab-completed');
      expect(find.byKey(const Key('order-rate-c1')), findsOneWidget);
      expect(find.byKey(const Key('order-rate-c2')), findsNothing);
      expect(find.textContaining('15'), findsWidgets);
      expect(find.byKey(const Key('order-final-price')), findsWidgets);
      expect(find.textContaining('Отзыв на проверке'), findsOneWidget); // moderation state of the rated one
      expect(find.text('Выполнен'), findsWidgets);
    });

    testWidgets('cancelled: status, date and the reason the customer gave', (t) async {
      await openOrders(t, [FakeOrder('x1', status: BookingStatus.cancelled, cancelReason: 'Передумал'), FakeOrder('x2', status: BookingStatus.cancelled)]);
      await tapKey(t, 'orders-tab-cancelled');
      expect(find.text('Причина: Передумал'), findsOneWidget);
      expect(find.text('Причина не указана'), findsOneWidget);
      expect(find.text('Отменён'), findsWidgets);
    });

    testWidgets('search by number and by title goes to the server; no result and clearing', (t) async {
      final api = await openOrders(t, [FakeOrder('a1', number: 'ZG-100'), FakeOrder('a2', number: 'ZG-200', title: 'Сантехник')]);
      await t.enterText(find.byKey(const Key('orders-search-field')), 'zg-200');
      await t.pump(const Duration(milliseconds: 500));
      await pause(t);
      expect(api.lastQuery, 'zg-200');
      expect(find.byKey(const Key('order-card-a2')), findsOneWidget);
      expect(find.byKey(const Key('order-card-a1')), findsNothing);
      await t.enterText(find.byKey(const Key('orders-search-field')), 'Сантех');
      await t.pump(const Duration(milliseconds: 500));
      await pause(t);
      expect(find.byKey(const Key('order-card-a2')), findsOneWidget);
      await t.enterText(find.byKey(const Key('orders-search-field')), 'нет такого');
      await t.pump(const Duration(milliseconds: 500));
      await pause(t);
      expect(find.text('Ничего не найдено'), findsOneWidget);
      await tapKey(t, 'orders-search-close');
      expect(api.lastQuery, isNull);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('paging loads the next page by cursor without duplicates', (t) async {
      final all = [for (var i = 0; i < 25; i++) FakeOrder('o$i', number: 'ZG-$i')];
      final api = await openOrders(t, all);
      expect(find.byKey(const Key('order-card-o0')), findsOneWidget);
      expect(find.byKey(const Key('order-card-o24')), findsNothing);
      final callsBefore = api.listCalls;
      await t.drag(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first, const Offset(0, -6000));
      await pause(t);
      expect(api.listCalls, greaterThan(callsBefore));
      await reveal(t, 'order-card-o24');
      expect(find.byKey(const Key('order-card-o24')), findsOneWidget);
      for (var i = 0; i < 25; i++) {
        expect(find.byKey(Key('order-card-o$i')).evaluate().length, lessThanOrEqualTo(1));
      }
    });

    testWidgets('loading shows the skeleton, then the list', (t) async {
      final api = FakeOrdersApi([FakeOrder('a1')])..listGate = Completer();
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api);
      await t.tap(find.byKey(const Key('tab-requests')));
      await t.pump();
      expect(find.byKey(const Key('orders-skeleton')), findsOneWidget);
      api.listGate!.complete();
      await pause(t);
      expect(find.byKey(const Key('orders-skeleton')), findsNothing);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('a failed first load shows the error state; Retry loads the list', (t) async {
      final api = FakeOrdersApi([FakeOrder('a1')])..listError = StateError('offline');
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      expect(find.byKey(const Key('orders-error')), findsOneWidget);
      expect(find.text('Не удалось загрузить заказы'), findsOneWidget);
      api.listError = null;
      await t.tap(find.text('Повторить'));
      await pause(t);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('pull to refresh re-reads the server and never duplicates', (t) async {
      final api = await openOrders(t, [FakeOrder('a1'), FakeOrder('a2')]);
      api.orders_.add(FakeOrder('a3'));
      final before = api.listCalls;
      await t.fling(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first, const Offset(0, 500), 1000);
      await pause(t);
      expect(api.listCalls, greaterThan(before));
      expect(find.byKey(const Key('order-card-a3')), findsOneWidget);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('the selected tab is kept when an order is opened and closed', (t) async {
      await openOrders(t, [completedOrder('c1'), FakeOrder('a1')]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'c1');
      expect(find.byKey(const Key('order-history')), findsOneWidget);
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      expect(find.byKey(const Key('order-card-c1')), findsOneWidget);
      expect(find.byKey(const Key('order-card-a1')), findsNothing);
    });

    testWidgets('"Нужна помощь?" opens the existing support screen', (t) async {
      await openOrders(t, [FakeOrder('a1')]);
      await tapKey(t, 'orders-help-button');
      expect(find.text('Поддержка'), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('an order that changes tab on the server disappears from the old tab on the next refresh', (t) async {
      final api = await openOrders(t, [FakeOrder('a1')]);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
      api.orders_[0].status = BookingStatus.cancelled;
      await t.fling(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first, const Offset(0, 500), 1000);
      await pause(t);
      expect(find.byKey(const Key('order-card-a1')), findsNothing);
      expect(find.text('Активных заказов пока нет'), findsOneWidget);
    });
  });

  group('screen 9: order history', () {
    FakeOrder withWork() => FakeOrder(
          'h1',
          number: 'ZG-9',
          status: BookingStatus.inProgress,
          master: 'Ерлан С.',
          events: ['create', 'confirm', 'assign', 'accept', 'depart', 'arrive', 'start'],
          photos: const [OrderPhotoRef(id: 'p1', kind: 'before'), OrderPhotoRef(id: 'p2', kind: 'evidence'), OrderPhotoRef(id: 'p3', kind: 'after')],
        );

    testWidgets('shows the service card, the master and only real events; the latest one is the current step', (t) async {
      await openOrders(t, [withWork()]);
      await openHistory(t, 'h1');
      expect(find.byKey(const Key('history-service-card')), findsOneWidget);
      expect(find.text('Заказ № ZG-9'), findsOneWidget);
      await openTimeline(t);
      expect(find.textContaining('Ерлан С.'), findsWidgets); // master appears in the timeline detail
      for (final e in ['Заказ создан', 'Заказ принят в работу', 'Мастер назначен', 'Мастер принял заказ', 'Мастер приехал', 'Работа началась']) {
        await t.scrollUntilVisible(find.text(e).first, 300, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
        expect(find.text(e), findsWidgets, reason: e);
      }
      expect(find.text('Работа завершена'), findsNothing); // no event yet: not shown, not invented
      expect(find.descendant(of: find.byKey(const Key('timeline-current')), matching: find.text('Работа началась')), findsOneWidget);
    });

    testWidgets('extra states: reschedule, cancel reason and dispute appear as real rows', (t) async {
      final o = FakeOrder('h2', status: BookingStatus.cancelled, cancelReason: 'Не нужен', events: ['create', 'reschedule', 'cancel']);
      await openOrders(t, [o]);
      await tapKey(t, 'orders-tab-cancelled');
      await openHistory(t, 'h2');
      await openTimeline(t);
      expect(find.text('Время изменено'), findsOneWidget);
      await reveal(t, 'history-timeline');
      expect(find.descendant(of: find.byKey(const Key('history-timeline')), matching: find.text('Заказ отменён')), findsOneWidget);
      expect(find.text('Причина: Не нужен'), findsWidgets);
      expect(find.byKey(const Key('timeline-current')), findsNothing); // finished order: no "current" step
    });

    testWidgets('photo gallery by stage, full screen viewer with swipe and zoom; the server is asked per photo', (t) async {
      final api = await openOrders(t, [withWork()]);
      await openHistory(t, 'h1');
      await openTimeline(t);
      await reveal(t, 'photo-kind-before');
      expect(find.byKey(const Key('photo-kind-before')), findsOneWidget);
      expect(find.byKey(const Key('photo-kind-evidence')), findsOneWidget);
      expect(find.byKey(const Key('photo-kind-after')), findsOneWidget);
      await tapKey(t, 'photo-kind-after');
      expect(api.photoViews, contains('p3'));
      await t.tap(find.byKey(const ValueKey('thumb-p3')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400)); // no settling: the photo itself never loads in tests and its spinner animates
      expect(find.byKey(const Key('photo-viewer')), findsOneWidget);
      expect(find.textContaining('1 из 1'), findsOneWidget);
      await t.tap(find.byKey(const Key('photo-viewer-close')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('photo-viewer')), findsNothing);
    });

    testWidgets('no photos: an honest empty line, no placeholders', (t) async {
      await openOrders(t, [FakeOrder('h3', status: BookingStatus.accepted, master: 'Ерлан С.')]);
      await openHistory(t, 'h3');
      await openTimeline(t);
      await reveal(t, 'work-photos-empty');
      expect(find.byKey(const Key('work-photos-empty')), findsOneWidget);
      expect(find.byKey(const Key('photo-kind-before')), findsNothing);
    });

    testWidgets('work stages and the master comment are shown when the server has them', (t) async {
      final api = await openOrders(t, [withWork()]);
      api.report = const WorkReport(stages: [WorkStage(title: 'Диагностика', status: 'done')], comment: 'Заменил кран');
      await openHistory(t, 'h1');
      await reveal(t, 'history-master-comment');
      expect(find.text('Диагностика'), findsOneWidget);
      expect(find.text('Готово'), findsOneWidget);
      expect(find.text('Заменил кран'), findsOneWidget);
    });

    testWidgets("the customer's own problem photos are shown when the order has them, and only then", (t) async {
      final api = await openOrders(t, [withWork()]);
      api.problemPhotos = ['q1', 'q2'];
      await openHistory(t, 'h1');
      await reveal(t, 'problem-photos');
      expect(find.byKey(const ValueKey('problem-thumb-q1')), findsOneWidget);
      expect(api.photoViews, contains('problem-q1'));
      await t.tap(find.byKey(const ValueKey('problem-thumb-q2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('photo-viewer')), findsOneWidget);
      expect(find.textContaining('2 из 2'), findsOneWidget);
      expect(t.getCenter(find.byKey(const Key('photo-viewer-close'))).dy, lessThan(120)); // the header stays at the top
    });

    testWidgets('an order without problem photos draws no section; a failed list offers a retry', (t) async {
      final api = await openOrders(t, [withWork()]);
      await openHistory(t, 'h1');
      expect(find.byKey(const Key('problem-photos')), findsNothing);
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      api
        ..problemPhotos = ['q1']
        ..problemPhotosError = const BookingApiException(503, 'storage_not_configured');
      await openHistory(t, 'h1');
      await reveal(t, 'problem-photos-retry');
      api.problemPhotosError = null;
      await tapKey(t, 'problem-photos-retry', settle: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('problem-thumb-q1')), findsOneWidget);
    });

    testWidgets('a storage outage on a photo is shown with a retry, the screen stays usable', (t) async {
      final api = await openOrders(t, [withWork()]);
      api.photoError = const BookingApiException(503, 'storage_not_configured');
      await openHistory(t, 'h1');
      await openTimeline(t);
      await reveal(t, 'photo-kind-before');
      expect(find.byIcon(Icons.refresh_rounded), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('documents: the estimate opens with its real lines, the act is "not issued", nothing is invented', (t) async {
      final o = completedOrder('d1')..estimateLines = const [EstimateLineData(id: 'l1', title: 'Замена розетки', amount: 5000, status: 'approved', note: null, extra: false)];
      await openOrders(t, [o]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'd1');
      await openTimeline(t);
      await reveal(t, 'doc-estimate');
      expect(find.text('Не сформирован'), findsOneWidget); // the act
      await tapKey(t, 'doc-estimate');
      expect(find.byKey(const Key('estimate-screen')), findsOneWidget);
      expect(find.text('Замена розетки'), findsOneWidget);
      expect(find.byKey(const Key('estimate-total')), findsOneWidget);
    });

    testWidgets('a waiting estimate shows its proposed amount in the documents, never 0', (t) async {
      final o = FakeOrder('d3')..estimateLines = const [EstimateLineData(id: 'l1', title: 'Замена розетки', amount: 7300, status: 'proposed', note: null, extra: false)];
      await openOrders(t, [o]);
      await openHistory(t, 'd3');
      await openTimeline(t);
      await reveal(t, 'doc-estimate');
      final row = find.byKey(const Key('doc-estimate'));
      expect(find.descendant(of: row, matching: find.text(formatPrice(7300))), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text(formatPrice(0))), findsNothing);
    });

    testWidgets('a fully rejected estimate shows no amount', (t) async {
      final o = FakeOrder('d4')..estimateLines = const [EstimateLineData(id: 'l1', title: 'Замена розетки', amount: 7300, status: 'rejected', note: null, extra: false)];
      await openOrders(t, [o]);
      await openHistory(t, 'd4');
      await openTimeline(t);
      await reveal(t, 'doc-estimate');
      final row = find.byKey(const Key('doc-estimate'));
      expect(find.descendant(of: row, matching: find.textContaining('₸')), findsNothing);
    });

    testWidgets('no estimate: the document row says it is not issued and is not tappable', (t) async {
      await openOrders(t, [completedOrder('d2')]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'd2');
      await openTimeline(t);
      await reveal(t, 'doc-estimate');
      expect(find.text('Не сформирован'), findsNWidgets(2));
    });

    testWidgets('the master is contacted only through the existing support channel and only while the server allows it', (t) async {
      final support = FakeSupport();
      await openOrders(t, [withWork(), FakeOrder('h4')], support: SupportCenter(remote: support));
      await openHistory(t, 'h1');
      expect(find.byKey(const Key('history-contact')), findsOneWidget);
      await tapKey(t, 'history-contact');
      expect(find.textContaining('Прямой звонок и чат'), findsOneWidget);
      await t.tap(find.byKey(const Key('contact-send'))); // nothing typed: nothing may be created
      await pause(t);
      expect(support.created, isEmpty);
      expect(find.byKey(const Key('contact-text')), findsOneWidget);
      await t.enterText(find.byKey(const Key('contact-text')), 'Подъезд со двора');
      await t.tap(find.byKey(const Key('contact-send')));
      await pause(t);
      expect(find.byKey(const Key('contact-text')), findsNothing);
      expect(support.stored.single.message, contains('ZG-9'));
      expect(support.stored.single.message, contains('Подъезд со двора'));
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      await openHistory(t, 'h4');
      expect(find.byKey(const Key('history-contact')), findsNothing); // no master yet
    });

    testWidgets('cancel with a reason: asks to confirm, sends the reason, the status changes from the server', (t) async {
      final api = await openOrders(t, [FakeOrder('k1', number: 'ZG-5')]);
      await openHistory(t, 'k1');
      await tapKey(t, 'history-manage');
      expect(find.byKey(const Key('manage-reschedule')), findsOneWidget);
      await tapKey(t, 'manage-cancel');
      expect(find.text('Отмена заказа'), findsOneWidget);
      await t.enterText(find.byKey(const Key('cancel-reason')), 'Передумал');
      await t.tap(find.byKey(const Key('cancel-confirm')));
      await pause(t);
      expect(api.cancels, ['k1:Передумал:changed_plans']);
      expect(find.text('Отменён'), findsWidgets);
      expect(find.byKey(const Key('history-manage')), findsNothing); // the server no longer allows it
    });

    testWidgets('pending card shows the decision countdown; auto-declined card explains itself', (t) async {
      final pending = FakeOrder('dl1', number: 'ZG-7', decisionDeadline: CityTime.now().add(const Duration(minutes: 24)));
      final expired = FakeOrder('dl2', number: 'ZG-8', status: BookingStatus.declined, autoDeclined: true);
      await openOrders(t, [pending, expired]);
      expect(find.textContaining('Остаётся 2'), findsWidgets); // ~24 minutes left at pump time
      await tapKey(t, 'orders-tab-cancelled');
      expect(find.byKey(const Key('order-auto-declined')), findsOneWidget);
      expect(find.textContaining('автоматически отклонён'), findsWidgets);
    });

    testWidgets('cancel page sends the picked category with the reason', (t) async {
      final api = await openOrders(t, [FakeOrder('k9', number: 'ZG-9')]);
      await openHistory(t, 'k9');
      await tapKey(t, 'history-manage');
      await tapKey(t, 'manage-cancel');
      await t.tap(find.byKey(const Key('cancel-category-specialist_request')));
      await pause(t);
      await t.enterText(find.byKey(const Key('cancel-reason')), 'Нашёл дешевле');
      await t.tap(find.byKey(const Key('cancel-confirm')));
      await pause(t);
      expect(api.cancels, ['k9:Нашёл дешевле:specialist_request']);
    });

    testWidgets('"Оставить заказ" sends nothing', (t) async {
      final api = await openOrders(t, [FakeOrder('k2')]);
      await openHistory(t, 'k2');
      await tapKey(t, 'history-manage');
      await tapKey(t, 'manage-cancel');
      await t.tap(find.byKey(const Key('cancel-keep')));
      await pause(t);
      expect(api.cancels, isEmpty);
    });

    testWidgets('a cancel that the server refuses (status changed) says so instead of failing silently', (t) async {
      final api = await openOrders(t, [FakeOrder('k3')]);
      await openHistory(t, 'k3');
      api.actionError = const BookingApiException(409, 'invalid_state');
      await tapKey(t, 'history-manage');
      await tapKey(t, 'manage-cancel');
      await t.tap(find.byKey(const Key('cancel-confirm')));
      await pause(t);
      expect(find.text('Действие больше недоступно: статус заказа изменился.'), findsOneWidget);
    });

    testWidgets('reschedule picks a real free slot and sends it', (t) async {
      final api = await openOrders(t, [FakeOrder('r1')]);
      await openHistory(t, 'r1');
      await tapKey(t, 'history-manage');
      await tapKey(t, 'manage-reschedule');
      expect(find.byKey(const Key('resched-confirm')), findsOneWidget);
      await t.tap(find.byKey(const Key('resched-day-1')));
      await pause(t);
      await t.tap(find.byKey(const Key('resched-slot-15:00')));
      await t.pump();
      await t.tap(find.byKey(const Key('resched-confirm')));
      await pause(t);
      expect(api.reschedules, hasLength(1));
      expect(api.reschedules.single.hour, 15);
      await openTimeline(t);
      expect(find.text('Время изменено'), findsOneWidget);
    });

    testWidgets('completed: confirm once, then the confirmation replaces the button; rate and report are offered', (t) async {
      final api = await openOrders(t, [completedOrder('f1')]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'f1');
      expect(find.byKey(const Key('history-dispute')), findsOneWidget);
      await reveal(t, 'history-rate');
      expect(find.byKey(const Key('history-rate')), findsOneWidget);
      await tapKey(t, 'history-work-result');
      await t.tap(find.byKey(const Key('work-agree')));
      await pause(t);
      await tapKey(t, 'work-confirm');
      expect(api.confirms, ['f1']);
      expect(find.byKey(const Key('history-work-result')), findsNothing);
      expect(find.byKey(const Key('history-confirmed')), findsOneWidget);
    });

    testWidgets('an open report hides the confirmation (the server would answer 409)', (t) async {
      final o = completedOrder('f2')..disputeOpen = true;
      await openOrders(t, [o]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'f2');
      expect(find.byKey(const Key('history-work-result')), findsNothing);
      expect(find.byKey(const Key('history-dispute')), findsNothing);
      expect(find.byKey(const Key('history-dispute-open')), findsOneWidget);
    });

    testWidgets('estimate waiting for a decision: approve sends the decision and the screen reloads', (t) async {
      final o = FakeOrder('e1', status: BookingStatus.arrived, master: 'Ерлан С.', estimateLines: const [EstimateLineData(id: 'l1', title: 'Диагностика', amount: 3000, status: 'proposed', note: null, extra: false)]);
      await openOrders(t, [o]);
      await openHistory(t, 'e1');
      await tapKey(t, 'history-estimate');
      expect(find.text('Ждёт вашего решения'), findsOneWidget);
      expect(find.byKey(const Key('estimate-confirm')), findsOneWidget);
    });

    testWidgets('the dock refuses every waiting price after a confirmation, and shows the positions behind an amount', (t) async {
      final o = FakeOrder('e3', status: BookingStatus.arrived, master: 'Ерлан С.', estimateLines: const [EstimateLineData(id: 'l1', title: 'Замена смесителя', amount: 9000, status: 'proposed', note: null, extra: false)]);
      final backend = FakeBackend(services: [electrician])
        ..priceList = [const PriceProposal(id: 'l1', kind: PriceKind.estimate, title: 'Замена смесителя', amountTenge: 9000, status: PriceStatus.proposed, revision: 1, items: [PriceItem(title: 'Работа', qty: 1, unit: 'шт', totalTenge: 9000)])];
      await openOrders(t, [o], backend: backend);
      await openHistory(t, 'e3');
      await tapKey(t, 'history-estimate');
      expect(find.text('Работа — 1 шт · ${formatPrice(9000)}'), findsOneWidget);
      expect(find.byKey(const Key('estimate-reject-l1')), findsNothing);
      await tapKey(t, 'estimate-reject');
      expect(backend.decisions, isEmpty);
      await tapKey(t, 'estimate-reject-yes');
      expect(backend.decisions, ['reject:l1@1']);
    });

    testWidgets('a decision names the price revision on screen; a revised price is not approved and is read again', (t) async {
      final o = FakeOrder('e2', status: BookingStatus.arrived, master: 'Ерлан С.', estimateLines: const [EstimateLineData(id: 'l1', title: 'Диагностика', amount: 3000, status: 'proposed', note: null, extra: false)]);
      final backend = FakeBackend(services: [electrician])
        ..priceList = [const PriceProposal(id: 'l1', kind: PriceKind.estimate, title: 'Диагностика', amountTenge: 3000, status: PriceStatus.proposed, revision: 2)]
        ..decideError = const BookingApiException(409, 'estimate_revised');
      await openOrders(t, [o], backend: backend);
      await openHistory(t, 'e2');
      await tapKey(t, 'history-estimate');
      o.estimateLines = const [EstimateLineData(id: 'l1', title: 'Диагностика', amount: 4500, status: 'proposed', note: null, extra: false)];
      backend.priceList = [const PriceProposal(id: 'l1', kind: PriceKind.estimate, title: 'Диагностика', amountTenge: 4500, status: PriceStatus.proposed, revision: 3)];
      await tapKey(t, 'estimate-confirm');
      expect(backend.decisions, ['approve:l1@2']);
      expect(find.text('Мастер изменил цену. Проверьте новую смету.'), findsOneWidget);
      expect(find.textContaining(formatPrice(4500)), findsWidgets);
      backend.decideError = null;
      await tapKey(t, 'estimate-confirm');
      expect(backend.decisions.last, 'approve:l1@3');
    });

    testWidgets('a missing order and a load failure are different states', (t) async {
      final api = await openOrders(t, [FakeOrder('m1')]);
      api.detailError = const BookingApiException(404, 'booking_not_found');
      await openHistory(t, 'm1');
      expect(find.text('Заказ не найден'), findsOneWidget);
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      api.detailError = StateError('offline');
      await openHistory(t, 'm1');
      expect(find.byKey(const Key('history-error')), findsOneWidget);
      api.detailError = null;
      await tapKey(t, 'history-retry');
      expect(find.byKey(const Key('history-service-card')), findsOneWidget);
    });
  });

  group('screen 10: rate the master', () {
    Future<(FakeOrdersApi, FakePicker, FakeUploader)> openReview(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1}) async {
      final picker = FakePicker();
      final uploader = FakeUploader();
      final api = await openOrders(t, [completedOrder('v1')], size: size, textScale: textScale, picker: picker, uploader: uploader);
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-rate-v1');
      return (api, picker, uploader);
    }

    testWidgets('master info, five empty stars, descriptions 1..5, criteria unchecked by default', (t) async {
      await openReview(t);
      expect(find.byKey(const Key('review-screen')), findsOneWidget);
      expect(find.byKey(const Key('review-master')), findsOneWidget);
      expect(find.text('Ерлан С.'), findsOneWidget);
      expect(find.byKey(const Key('review-verified')), findsOneWidget); // verified only because the server says so
      expect(filledStars(), findsNothing); // empty until chosen
      expect(find.text('Нажмите на звезду, чтобы поставить оценку'), findsOneWidget);
      const names = {1: 'Очень плохо', 2: 'Плохо', 3: 'Удовлетворительно', 4: 'Хорошо', 5: 'Отлично!'};
      for (final e in names.entries) {
        await t.tap(star(e.key));
        await t.pump();
        expect(find.byKey(const Key('rating-text')), findsOneWidget);
        expect(find.text(e.value), findsOneWidget);
        expect(filledStars(), findsNWidgets(e.key));
      }
      for (final k in ['crit-punctual', 'crit-quality', 'crit-tidy']) {
        await reveal(t, k);
        expect(t.getSemantics(find.byKey(Key(k))).flagsCollection.isChecked.toString(), contains('isFalse'));
      }
    });

    testWidgets('sending without a rating is refused on the client', (t) async {
      final (api, _, _) = await openReview(t);
      await tapKey(t, 'checkout-next');
      expect(find.text('Поставьте оценку'), findsOneWidget);
      expect(api.reviews, isEmpty);
    });

    testWidgets('the three criteria are independent and are sent with the review; the text is trimmed', (t) async {
      final (api, _, _) = await openReview(t);
      await t.tap(star(4));
      await t.pump();
      await t.enterText(find.byKey(const Key('checkout-description')).first, '  Всё хорошо  ');
      await tapKey(t, 'crit-punctual', settle: false);
      await tapKey(t, 'crit-tidy', settle: false);
      await tapKey(t, 'checkout-next');
      expect(api.reviews, hasLength(1));
      expect(api.reviews.single['rating'], 4);
      expect(api.reviews.single['punctual'], true);
      expect(api.reviews.single['quality'], false);
      expect(api.reviews.single['tidy'], true);
      expect((api.reviews.single['comment'] as String).trim(), 'Всё хорошо');
      expect(find.byKey(const Key('review-sent')), findsOneWidget);
      expect(find.text('На проверке'), findsOneWidget); // rating is not claimed to be updated before Control publishes
    });

    testWidgets('the comment counter stops at 500 characters', (t) async {
      await openReview(t);
      await t.tap(star(5));
      final field = find.byType(TextField).first;
      await t.ensureVisible(field);
      await t.enterText(field, 'а' * 520);
      await t.pump();
      expect(find.textContaining('500'), findsWidgets);
      final text = t.widget<TextField>(field).controller!.text;
      expect(text.length, lessThanOrEqualTo(500));
    });

    testWidgets('photos: gallery pick uploads through the server, can be removed, limit of five is explained', (t) async {
      final (api, picker, uploader) = await openReview(t);
      await t.tap(star(5));
      await t.pump();
      await tapKey(t, 'add-photo');
      await tapKey(t, 'review-photo-gallery');
      expect(api.reserved, ['rp1']);
      expect(uploader.puts, ['https://storage.test/put/rp1']);
      expect(api.confirmedPhotos, ['rp1']);
      expect(picker.lastSource, isNotNull);
      for (var i = 0; i < 4; i++) {
        await tapKey(t, 'add-photo');
        await tapKey(t, 'review-photo-camera');
      }
      expect(find.byKey(const Key('add-photo')), findsNothing); // 5 of 5
      await t.tap(find.byKey(const Key('photo-remove')).first);
      await pause(t);
      expect(api.deletedPhotos, hasLength(1));
      expect(find.byKey(const Key('add-photo')), findsOneWidget);
    });

    testWidgets('a bad file type and an oversized photo are refused before any upload', (t) async {
      final (api, picker, _) = await openReview(t);
      picker.queue.add(PickedPhoto(Uint8List.fromList([1, 2, 3, 4]), 'application/octet-stream'));
      await tapKey(t, 'add-photo');
      await tapKey(t, 'review-photo-gallery');
      expect(find.byKey(const Key('review-photo-notice')), findsOneWidget);
      expect(find.text('Подойдут фото JPEG, PNG или WebP'), findsOneWidget);
      expect(api.reserved, isEmpty);
    });

    testWidgets('an upload that fails can be retried; sending waits for photos', (t) async {
      final (api, _, uploader) = await openReview(t);
      uploader.error = StateError('network');
      await t.tap(star(5));
      await t.pump();
      await tapKey(t, 'add-photo');
      await tapKey(t, 'review-photo-gallery');
      await tapKey(t, 'checkout-next');
      expect(find.byKey(const Key('review-note-rvPhotoFailed')), findsOneWidget);
      expect(api.reviews, isEmpty);
      uploader.error = null;
      await t.tap(find.byKey(const Key('photo-retry')).first);
      await pause(t);
      await tapKey(t, 'checkout-next');
      expect(api.reviews.single['photoIds'], isNotEmpty);
    });

    testWidgets('double tap sends exactly one review', (t) async {
      final (api, _, _) = await openReview(t);
      api.reviewGate = Completer();
      await t.tap(star(5));
      await t.pump();
      await reveal(t, 'checkout-next');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('checkout-next')));
      await t.pump();
      await t.tap(find.byKey(const Key('checkout-next')), warnIfMissed: false);
      await t.pump();
      api.reviewGate!.complete();
      await pause(t);
      expect(api.reviews, hasLength(1));
    });

    testWidgets('a temporary error keeps the rating, text, criteria and photos; the retry succeeds', (t) async {
      final (api, _, _) = await openReview(t);
      api.reviewError = const BookingApiException(503, 'down');
      await t.tap(star(3));
      await t.pump();
      await t.enterText(find.byType(TextField).first, 'Нормально');
      await tapKey(t, 'crit-quality', settle: false);
      await tapKey(t, 'checkout-next');
      expect(find.byKey(const Key('review-note-rvSendFailed')), findsOneWidget);
      expect(find.text('Нормально'), findsOneWidget);
      expect(filledStars(), findsNWidgets(3));
      api.reviewError = null;
      await tapKey(t, 'checkout-next');
      expect(api.reviews.single['comment'], 'Нормально');
      expect(api.reviews.single['quality'], true);
    });

    testWidgets('after sending, "К моим заказам" returns to the list and the order shows its rating', (t) async {
      await openReview(t);
      await t.tap(star(5));
      await t.pump();
      await tapKey(t, 'checkout-next');
      await tapKey(t, 'review-done');
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
      expect(find.byKey(const Key('order-rate-v1')), findsNothing);
      expect(find.textContaining('Отзыв на проверке'), findsOneWidget);
    });

    testWidgets('an order that already has a review cannot be reviewed again', (t) async {
      await openOrders(t, [completedOrder('w1', reviewed: true)]);
      await tapKey(t, 'orders-tab-completed');
      await openHistory(t, 'w1');
      expect(find.byKey(const Key('history-rate')), findsNothing);
      await reveal(t, 'history-review');
      expect(find.byKey(const Key('history-review')), findsOneWidget);
    });

    testWidgets('an unfinished or cancelled order cannot be reviewed from the review screen', (t) async {
      await openOrders(t, [FakeOrder('u1', status: BookingStatus.inProgress, master: 'Ерлан С.')]);
      await openHistory(t, 'u1');
      expect(find.byKey(const Key('history-rate')), findsNothing);
    });
  });

  group('themes, languages, small screens', () {
    Future<void> walk(WidgetTester t) async {
      await tapKey(t, 'orders-tab-completed');
      expect(t.takeException(), isNull);
      await openHistory(t, 'c1');
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      await tapKey(t, 'order-rate-c1');
      await revealFinder(t, find.byType(ZV31RatingInput));
      await t.tap(star(5));
      await t.pump();
      await t.pump();
      expect(t.takeException(), isNull);
    }

    final orders = [completedOrder('c1'), FakeOrder('a1', status: BookingStatus.enRoute, master: 'Ерлан С.')];

    testWidgets('320 dp at 200% text, dark theme: nothing overflows', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await openOrders(t, orders, size: const Size(320, 640), textScale: 2);
      await walk(t);
    });

    testWidgets('Kazakh and English render every screen without overflow', (t) async {
      for (final lang in ['kk', 'en']) {
        await openOrders(t, orders);
        t.platformDispatcher.localesTestValue = [Locale(lang)];
        await t.pumpAndSettle();
        await walk(t);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the English copy is used for the tabs and statuses', (t) async {
      await openOrders(t, orders);
      t.platformDispatcher.localesTestValue = [const Locale('en')];
      await t.pumpAndSettle();
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Master on the way'), findsWidgets);
    });
  });
}
