import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/dispute_detail_screen.dart';
import 'package:zangar_business/ui/employee_activity_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/overview_screen.dart';
import 'package:zangar_business/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'services_test.dart' show FakePhotoPicker, FakePhotoUploader, FakeServices;
import 'ui_test.dart' show FakeApi, aida, erlan, pump;

Order namedOrder(OrderStatus status, String id, String title,
        {String? specialistId, String number = '', String? priceType, int? priceFrom, String? cancelledBy,
        DateTime? decisionDeadline, String? cancelReasonCategory, String? customerName}) =>
    Order(
      id: id,
      status: status,
      serviceTitle: title,
      slot: DateTime(2026, 12, 8, 10),
      street: 'Абая 10',
      apartment: '25',
      version: 1,
      specialistId: specialistId,
      specialistName: specialistId == null ? null : 'Ерлан',
      serviceId: 'svc1',
      orderNumber: number,
      priceType: priceType,
      priceFrom: priceFrom,
      currency: priceFrom == null ? null : 'KZT',
      cancelledBy: cancelledBy,
      decisionDeadline: decisionDeadline,
      cancelReasonCategory: cancelReasonCategory,
      customerName: customerName,
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('business themes use the violet accent #7025EF (light) with AA text pairs', () {
    final light = businessLightTheme();
    final dark = businessDarkTheme();
    expect(light.colorScheme.primary, const Color(0xFF7025EF));
    expect(light.extension<ZangarColors>()!.primary, const Color(0xFF7025EF));
    expect(light.extension<ZangarColors>()!.confirmed.fg, const Color(0xFF7025EF));
    expect(_contrast(light.colorScheme.primary, light.colorScheme.surface), greaterThanOrEqualTo(4.5));
    expect(_contrast(light.colorScheme.onPrimaryContainer, light.colorScheme.primaryContainer), greaterThanOrEqualTo(4.5));
    expect(dark.colorScheme.primary, const Color(0xFFC4B5FD));
    expect(_contrast(dark.colorScheme.primary, dark.scaffoldBackgroundColor), greaterThanOrEqualTo(4.5));
    expect(_contrast(dark.colorScheme.onPrimaryContainer, dark.colorScheme.primaryContainer), greaterThanOrEqualTo(4.5));
  });
  testWidgets('shell: five tabs Главная/Заказы/Услуги/Команда/Профиль in order', (t) async {
    await pump(t, FakeApi([]), openQueue: false);
    for (final label in ['Главная', 'Заказы', 'Услуги', 'Команда', 'Профиль']) {
      expect(
        find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    for (final key in ['tab-overview', 'tab-queue', 'tab-services', 'tab-team', 'tab-profile']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    // Услуги opens the services tab (add-service entry lives there).
    await t.tap(find.byKey(const Key('tab-services')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('add-service')), findsOneWidget);
  });

  testWidgets('overview: ref-11 hero, quick actions and KPI tiles from real lists', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик'),
      namedOrder(OrderStatus.confirmed, 'unassigned', 'Сантехник'),
      namedOrder(OrderStatus.completed, 'done', 'Уборка'),
    ]);
    api.financeData = const PartnerFinance(
      currency: 'KZT',
      todayRevenueTenge: 156000,
      totalPayableTenge: 900000,
      succeededPayments: 12,
      refundedTenge: 0,
    );
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    expect(find.text('Добро пожаловать!'), findsOneWidget);
    expect(find.text('Добавить услугу'), findsOneWidget);
    expect(find.text('График работы'), findsOneWidget);
    expect(find.text('Специалисты'), findsWidgets);
    expect(find.text('Аналитика'), findsOneWidget);
    for (final key in ['qa-add-service', 'qa-schedule', 'qa-team', 'qa-today']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    // KPI tiles (reference 11): new = pending, in work = open not pending,
    // waiting = confirmed without a specialist, revenue = the settlement-ledger sum.
    expect(find.text('Новых заказов'), findsOneWidget);
    expect(find.text('В работе'), findsWidgets);
    expect(find.text('Ожидают'), findsOneWidget);
    expect(find.text('Выручка'), findsOneWidget);
    expect(find.text('156\u00A0000 ₸'), findsOneWidget); // formatPrice groups with NBSP
    expect(find.text('Обзор за сегодня'), findsOneWidget);
    expect(find.text('Развивайте бизнес в ZANGAR'), findsOneWidget);
    expect(find.text('Последние заказы'), findsWidgets);
    await t.tap(find.byKey(const Key('qa-team')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('add-specialist')), findsOneWidget);
  });

  Widget hostApp(Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      );

  testWidgets('overview auto-refresh: the interval reloads silently and data stays visible', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001')]);
    await t.pumpWidget(hostApp(OverviewScreen(
      api: api,
      services: FakeServices(),
      openQueue: () {},
      openServices: () {},
      openTeam: () {},
      openProfile: () {},
      openNotifications: () {},
      autoRefreshInterval: const Duration(seconds: 5),
    )));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    expect(find.text('Добро пожаловать!'), findsOneWidget);

    api.orders = [namedOrder(OrderStatus.completed, 'new', 'Уборка', number: 'Z-100001')];
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2, reason: 'the timer fired exactly one silent reload');
    expect(find.text('Добро пожаловать!'), findsOneWidget, reason: 'no skeleton/error flash during silent reload');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets('queue auto-refresh: the interval reloads without clearing the list', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001')]);
    await t.pumpWidget(hostApp(QueueScreen(api: api, autoRefreshInterval: const Duration(seconds: 5))));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(api.listCalls, 1);
    expect(find.text('Электрик'), findsWidgets);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    await t.pump();
    expect(api.listCalls, 2);
    expect(find.text('Электрик'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  testWidgets('queue: status filters with counts and search narrow the server list', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'new', 'Электрик', number: 'Z-100001'),
      namedOrder(OrderStatus.completed, 'done', 'Сантехник', number: 'Z-100002'),
    ]);
    await pump(t, api);
    Finder pill(String key, String label, String count) => find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byWidgetPredicate((w) => w is Text && (w.data == label || w.data == count)),
        );
    expect(pill('orders-filter-all', 'Все', '2'), findsNWidgets(2));
    expect(pill('orders-filter-newOrders', 'Новые', '1'), findsNWidgets(2));
    expect(pill('orders-filter-completed', 'Завершённые', '1'), findsNWidgets(2));

    await t.tap(find.byKey(const Key('orders-search-toggle')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('orders-search')), 'сантех');
    await t.pumpAndSettle();
    expect(find.text('Сантехник'), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);

    await t.enterText(find.byKey(const Key('orders-search')), '');
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('orders-filter-cancelled')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-cancelled')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-no-results')), findsOneWidget);
    expect(find.text('Ничего не найдено'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('orders-filter-newOrders')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('orders-filter-newOrders')));
    await t.pumpAndSettle();
    expect(find.text('Электрик'), findsOneWidget);
    expect(find.text('Сантехник'), findsNothing);
  });

  testWidgets('queue: a connection failure shows the offline state, not a server error', (t) async {
    final api = FakeApi([])..listError = TimeoutException('timed out');
    await pump(t, api);
    expect(find.byKey(const Key('queue-offline')), findsOneWidget);
    expect(find.text('Нет подключения к интернету'), findsOneWidget);
  });

  testWidgets('reviews: aggregates per-order reviews of completed orders only', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010'),
      namedOrder(OrderStatus.completed, 'done2', 'Сантехник', number: 'Z-100011'),
      namedOrder(OrderStatus.pending, 'new', 'Уборка'),
    ]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Отлично', createdAt: DateTime(2026, 12, 9, 12)),
    );
    api.feedbackById['done2'] = OrderFeedback(
      review: OrderReview(rating: 3, comment: 'Нормально', createdAt: DateTime(2026, 12, 10, 12)),
    );
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(find.byKey(const Key('review-card-done2')), findsOneWidget);
    expect(find.text('4.0 / 5 · 2'), findsOneWidget);
    expect(find.text('Отлично'), findsOneWidget);
    expect(api.calls, contains('feedback:done1'));
    expect(api.calls, isNot(contains('feedback:new')));
  });

  testWidgets('reviews: honest empty state when the server returns no reviews', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик')]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    expect(find.text('Отзывов пока нет'), findsOneWidget);
  });

  testWidgets('order detail: price snapshot, cancelled-by and partner history from the server', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.cancelled, 'cx', 'Электрик', number: 'Z-100020', priceType: 'fixed', priceFrom: 8000, cancelledBy: 'consumer'),
    ]);
    api.eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: DateTime(2026, 12, 8, 9)),
      OrderEvent(action: 'cancel', fromStatus: 'pending', toStatus: 'cancelled', actorRole: 'consumer', at: DateTime(2026, 12, 8, 11)),
    ];
    await pump(t, api, size: const Size(400, 1400));
    expect(find.text('8 000 ₸'), findsOneWidget); // queue card price line, grouped like formatPrice
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-price')), findsOneWidget);
    expect(find.byKey(const Key('order-cancelled-by')), findsOneWidget);
    expect(find.text('Отменён клиентом'), findsWidgets);
    expect(find.text('История заказа'), findsOneWidget);
    expect(find.byKey(const Key('history-event-0')), findsOneWidget);
    expect(find.textContaining('Клиент'), findsWidgets);
    expect(api.calls, contains('events:cx'));
  });

  testWidgets('pending order shows the decision countdown; cancelled order shows the reason category only', (t) async {
    final deadline = DateTime.now().add(const Duration(minutes: 24));
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'fresh', 'Электрик', number: 'Z-100040', decisionDeadline: deadline),
      namedOrder(OrderStatus.cancelled, 'cx2', 'Сантехник', number: 'Z-100041', cancelledBy: 'consumer', cancelReasonCategory: 'changed_plans'),
    ]);
    await pump(t, api, size: const Size(400, 1400));
    // queue card: live countdown on the pending card, structured category on the cancelled card
    expect(find.byKey(const Key('order-decision-deadline-fresh')), findsOneWidget);
    expect(find.textContaining('Остаётся'), findsWidgets);
    expect(find.byKey(const Key('order-cancel-category-cx2')), findsOneWidget);
    expect(find.text('Причина отмены: Изменились планы'), findsWidgets);
    // pending opens the incoming screen (ref 17); its map button leads to the detail with the same countdown
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('incoming-deadline')), findsOneWidget);
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-decision-deadline')), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back'))); // detail -> incoming pops itself -> queue
    await t.pumpAndSettle();
    await t.tap(find.text('Сантехник'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-cancel-category')), findsOneWidget);
    // ref-30 card: the title and the structured category value are separate rows
    expect(find.text('Причина отмены'), findsOneWidget);
    expect(find.text('Изменились планы'), findsOneWidget);
  });

  testWidgets('order detail shows the masked customer name and honest mock call dialog', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.confirmed, 'call1', 'Электрик', number: 'Z-100042', customerName: 'Айгерим Н.'),
    ]);
    await pump(t, api, size: const Size(400, 1400));
    expect(find.text('Айгерим Н.'), findsWidgets); // queue card fact
    await t.tap(find.text('Электрик'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-customer')), findsOneWidget);
    expect(find.byKey(const Key('order-call-customer')), findsOneWidget);
    await t.tap(find.byKey(const Key('order-call-customer')));
    await t.pumpAndSettle();
    expect(api.calls, contains('requestCall:call1'));
    expect(find.byKey(const Key('call-session-dialog')), findsOneWidget);
    expect(find.textContaining('mock'), findsWidgets);
    expect(find.textContaining('тестовый режим'), findsWidgets);
    await t.tap(find.text('Закрыть'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('call-session-dialog')), findsNothing);
  });

  testWidgets('ref 17: pending card opens the incoming-order screen; accept confirms on the server', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.pending, 'in1', 'Сантехник', number: 'Z-100050', priceType: 'fixed', priceFrom: 18000,
          decisionDeadline: DateTime.now().add(const Duration(minutes: 24)), customerName: 'Айгерим Н.'),
    ]);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.text('Сантехник'));
    await t.pumpAndSettle();
    // ref-17 composition: decision header, countdown chip, masked customer, accept/decline
    expect(find.byKey(const Key('incoming-deadline')), findsOneWidget);
    expect(find.byKey(const Key('incoming-when')), findsOneWidget);
    expect(find.byKey(const Key('incoming-note')), findsNothing); // namedOrder carries no note
    expect(find.text('Новый заказ'), findsWidgets);
    expect(find.text('Требуется ваше решение'), findsOneWidget);
    expect(find.text('№ Z-100050'), findsOneWidget);
    expect(find.text('18 000 ₸'), findsOneWidget);
    expect(find.text('Айгерим Н.'), findsWidgets);
    expect(find.byKey(const Key('incoming-call')), findsOneWidget);
    expect(find.byKey(const Key('incoming-accept')), findsOneWidget);
    expect(find.byKey(const Key('incoming-decline')), findsOneWidget);
    await t.tap(find.byKey(const Key('incoming-accept')));
    await t.pumpAndSettle();
    expect(api.calls, contains('confirm:in1'));
    // back in the queue the order is confirmed (assign button appears)
    expect(find.byKey(const Key('queue-assign-in1')), findsOneWidget);
  });

  testWidgets('disputes: partner-wide list, status filter reaches the server, tap opens the order', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100030')]);
    api.disputeListData = [
      PartnerDisputeItem(
        id: 'd1',
        bookingId: 'done1',
        orderNumber: 'Z-100030',
        serviceTitle: 'Электрик',
        reason: 'quality',
        description: 'Розетка не работает',
        status: DisputeStatus.open,
        createdAt: DateTime(2026, 12, 10, 12),
      ),
    ];
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-disputes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-card-d1')), findsOneWidget);
    expect(find.text('Розетка не работает'), findsOneWidget);
    expect(find.byKey(const Key('dispute-search')), findsOneWidget);
    expect(find.byKey(const Key('dispute-status-d1')), findsOneWidget);
    await t.enterText(find.byKey(const Key('dispute-search')), 'zzz-no-match');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('disputes-search-empty')), findsOneWidget);
    await t.enterText(find.byKey(const Key('dispute-search')), 'Розетка');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-card-d1')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('dispute-filter-resolved')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-filter-resolved')));
    await t.pumpAndSettle();
    expect(api.calls, contains('partnerDisputes:resolved'));
    await t.tap(find.byKey(const Key('dispute-filter-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-card-d1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-reason')), findsOneWidget); // the dispute detail opened (ref 32)
    expect(find.byKey(const Key('dispute-tab-thread')), findsOneWidget);
  });

  testWidgets('dispute detail: essence, positions, thread send with a photo, decided freeze', (t) async {
    final now = DateTime(2026, 12, 16, 16, 42);
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Сантехник', number: 'Z-100030')]);
    api.disputeThreads['done1:d1'] = [
      ThreadMessage(
        id: 'm1',
        authorRole: 'consumer',
        body: 'Просьба устранить протечку',
        photos: [ThreadPhoto(id: 'tp-open', contentType: 'image/jpeg', sizeBytes: 4096, status: 'uploaded', createdAt: now)],
        createdAt: now,
      ),
      ThreadMessage(id: 'm2', authorRole: 'business', body: 'Готовы выехать повторно', photos: const [], createdAt: now.add(const Duration(minutes: 28))),
    ];
    Future<void> open(DisputeStatus status, {String? resolution}) async {
      await t.pumpWidget(MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DisputeDetailScreen(
          api: api,
          bookingId: 'done1',
          disputeId: 'd1',
          orderNumber: 'Z-100030',
          serviceTitle: 'Сантехник',
          reason: 'quality',
          description: 'Розетка не работает',
          status: status,
          resolution: resolution,
          createdAt: now,
        ),
      ));
      await t.pumpAndSettle();
    }

    await open(DisputeStatus.open);
    expect(find.byKey(const Key('dispute-reason')), findsOneWidget);
    await t.scrollUntilVisible(find.text('Просьба устранить протечку'), 100, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    expect(find.text('Просьба устранить протечку'), findsOneWidget); // consumer position (details tab)
    expect(find.text('Готовы выехать повторно'), findsOneWidget); // company position
    await t.scrollUntilVisible(find.byKey(const Key('dispute-evidence-tp-open')), -100, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-evidence-tp-open')), findsOneWidget);
    // thread: send a text reply as the business
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dispute-composer-input')), 'Мастер приедет завтра в 10:00');
    await t.tap(find.byKey(const Key('dispute-send')));
    await t.pumpAndSettle();
    expect(api.calls.any((c) => c.startsWith('partnerPostDisputeMessage:d1:')), isTrue);
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    expect(find.text('Мастер приедет завтра в 10:00'), findsOneWidget);
    expect(api.disputeThreads['done1:d1']!.last.authorRole, 'business');
    // files tab lists the thread photos
    await t.tap(find.byKey(const Key('dispute-tab-files')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-file-tp-open')), findsOneWidget);

    // decided dispute: composer frozen, resolution visible
    await open(DisputeStatus.resolved, resolution: 'Мастер устранил по гарантии');
    await t.tap(find.byKey(const Key('dispute-tab-resolution')));
    await t.pumpAndSettle();
    expect(find.text('Мастер устранил по гарантии'), findsWidgets); // banner subtitle + resolution tab
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-closed-banner')), findsOneWidget);
    expect(find.byKey(const Key('dispute-composer-input')), findsNothing);
  });

  testWidgets('dispute detail: photo attach reserves, uploads, confirms, then sends', (t) async {
    final api = FakeApi([]);
    final uploader = FakePhotoUploader();
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: DisputeDetailScreen(
        api: api,
        bookingId: 'b1',
        disputeId: 'd9',
        reason: 'quality',
        description: 'Течёт смеситель',
        status: DisputeStatus.open,
        createdAt: DateTime(2026, 12, 16, 16, 42),
        photoPicker: FakePhotoPicker(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=')),
        photoUploader: uploader,
      ),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-attach-photo')));
    await t.pumpAndSettle();
    expect(api.calls, contains('partnerReserveDisputePhoto:d9'));
    expect(uploader.puts, hasLength(1));
    expect(api.calls, contains('partnerConfirmDisputePhoto:d9:tp1'));
    await t.enterText(find.byKey(const Key('dispute-composer-input')), 'Фото узла после ремонта');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-send')));
    await t.pumpAndSettle();
    expect(api.disputeThreads['b1:d9']!.single.photos.single.id, 'tp1');
    expect(find.byKey(const Key('dispute-photo-tp1')), findsOneWidget);
  });

  testWidgets('employee profile shows server statistics; a failure offers a retry', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик')])
      ..statsData = const SpecialistStats(specialistId: 'sp1', completedOrders: 12, activeOrders: 2, publishedReviews: 9, ratingAvg: 4.8);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-stats')), 100);
    await t.pumpAndSettle();
    expect(find.text('Статистика'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('4,8'), findsOneWidget);
    expect(find.byKey(const Key('employee-stat-completed')), findsOneWidget);
    expect(find.byKey(const Key('employee-stat-rating')), findsOneWidget);
    // on-time has no server definition (B11): honest em dash tile, never a fabricated %
    expect((t.widget(find.byKey(const Key('employee-stat-ontime'))) as Text).data, '—');
    expect(api.calls, contains('specialistStats:sp1'));

    final failing = FakeApi([])..statsError = const OrdersApiException(502, 'http_502');
    await pump(t, failing, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-stats')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-stats-failed')), findsOneWidget);
    failing.statsError = null;
    await t.tap(find.byKey(const Key('employee-stats-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-stats')), findsOneWidget);
  });

  testWidgets('team statistics: server aggregates, chart, employee rows sorted by completed orders', (t) async {
    final api = FakeApi([], team: [erlan, aida]);
    api.teamStatsData = const TeamStats(
      activeEmployees: 2,
      completedOrders: 12,
      revenueTenge: 150000,
      ratingAvg: 4.5,
      dailyCompleted: [1, 0, 3, 2, 4, 1, 1],
      employees: [
        TeamEmployeeStats(id: 'sp1', completed: 3, published: 2, rating: 4.5),
        TeamEmployeeStats(id: 'sp2', completed: 9, published: 7, rating: 5),
      ],
      busy: 1,
      free: 1,
      inactive: 0,
    );
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-team-stats')));
    await t.pumpAndSettle();
    expect(find.text('Статистика команды'), findsOneWidget);
    expect(api.calls, contains('teamStats'));
    expect(find.byKey(const Key('ts-chart')), findsOneWidget);
    expect(find.byKey(const Key('ts-load')), findsOneWidget);
    expect(find.byKey(const Key('team-stat-sp1')), findsOneWidget);
    expect(find.byKey(const Key('team-stat-sp2')), findsOneWidget);
    // sp2 (9 completed) sorts above sp1 (3 completed)
    expect(t.getTopLeft(find.byKey(const Key('team-stat-sp2'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('team-stat-sp1'))).dy));
    expect(find.text('5,0'), findsOneWidget);
    // switching the period reloads with the new range
    await t.tap(find.byKey(const Key('ts-period-month')));
    await t.pumpAndSettle();
    expect(api.lastTeamStatsRange!.duration.inDays, 29);
  });

  testWidgets('employee activity calendar counts orders per day and opens the day list', (t) async {
    final api = FakeApi([
      namedOrder(OrderStatus.confirmed, 'a1', 'Электрик', specialistId: 'sp1', number: 'Z-200001'),
      Order(
        id: 'a2',
        status: OrderStatus.completed,
        serviceTitle: 'Сантехник',
        slot: DateTime(2026, 12, 8, 12),
        street: 'Абая 10',
        apartment: '25',
        version: 1,
        specialistId: 'sp1',
        specialistName: 'Ерлан',
        serviceId: 'svc1',
        orderNumber: 'Z-200002',
      ),
      namedOrder(OrderStatus.pending, 'other', 'Уборка', specialistId: 'sp2'),
    ]);
    // namedOrder slots are 2026-12-08 10:00 for a1; a2 is the same day 12:00.
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-activity')), 100);
    await t.tap(find.byKey(const Key('employee-activity')));
    await t.pumpAndSettle();
    expect(find.text('Календарь занятости'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    // Deterministic month: pump the calendar directly in December 2026 (the button flow
    // above starts at the current month, which depends on the runner's clock).
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EmployeeActivityScreen(
        api: api,
        specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true),
        initialMonth: DateTime(2026, 12),
      ),
    ));
    await t.pumpAndSettle();
    // W4: week is the default mode; the month grid keeps its keys in month mode.
    await t.tap(find.byKey(const Key('activity-mode-month')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-day-2026-12-08')), findsOneWidget);
    await t.tap(find.byKey(const Key('activity-day-2026-12-08')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-order-a1')), findsOneWidget);
    expect(find.byKey(const Key('activity-order-a2')), findsOneWidget);
    await t.tap(find.byKey(const Key('activity-day-2026-12-09')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-empty-day')), findsOneWidget);
    // month navigation moves the grid away from December
    await t.tap(find.byKey(const Key('activity-prev-month')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-day-2026-11-30')), findsOneWidget);
    expect(find.byKey(const Key('activity-day-2026-12-08')), findsNothing);
  });

  testWidgets('employee activity week: timeline blocks, free gaps and summary from the server duration snapshot', (t) async {
    Order busy(String id, int hour, int duration) => Order(
          id: id,
          status: OrderStatus.assigned,
          serviceTitle: 'Замена смесителя',
          slot: DateTime(2026, 12, 8, hour),
          slotMinutes: duration,
          street: 'ул. Абая, 123',
          apartment: '45',
          version: 2,
          specialistId: 'sp1',
          specialistName: 'Ерлан',
          serviceId: 'svc1',
          orderNumber: 'Z-300010',
        );
    final api = FakeApi([busy('w1', 9, 120), busy('w2', 12, 120)]);
    api.days = [for (var weekday = 1; weekday <= 6; weekday++) WorkDay(weekday: weekday, start: '09:00', end: '19:00')];
    await pump(t, api, size: const Size(400, 1600));
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EmployeeActivityScreen(
        api: api,
        specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true, specialtyRu: 'Сантехник'),
        initialMonth: DateTime(2026, 12, 8),
      ),
    ));
    await t.pumpAndSettle();
    // week strip + identity/schedule card (ref 53)
    expect(find.byKey(const Key('activity-week-day-2026-12-08')), findsOneWidget);
    expect(find.byKey(const Key('activity-mode-week')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('activity-schedule-range'))) as Text).data, 'Пн – Сб');
    expect((t.widget(find.byKey(const Key('activity-schedule-hours'))) as Text).data, '09:00 – 19:00');
    // timeline: 09:00+120m block, 60m free gap, 12:00+120m block
    expect(find.text('Вторник, 8 декабря'), findsOneWidget);
    expect(find.byKey(const Key('activity-order-w1')), findsOneWidget);
    expect(find.byKey(const Key('activity-order-w2')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('activity-block-time-w1'))) as Text).data, '09:00 – 11:00');
    expect(find.byKey(const Key('activity-free-660')), findsOneWidget);
    expect(find.textContaining('Свободно (1 час)'), findsOneWidget);
    // summary tiles: 2 orders, 10h window - 4h busy = 6h free, 40% load
    expect((t.widget(find.byKey(const Key('activity-summary-orders-value'))) as Text).data, '2');
    expect((t.widget(find.byKey(const Key('activity-summary-free-value'))) as Text).data, '6 ч');
    expect((t.widget(find.byKey(const Key('activity-summary-load-value'))) as Text).data, '40%');
    // list mode keeps the week orders
    await t.tap(find.byKey(const Key('activity-mode-list')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-week-label')), findsOneWidget);
    expect(find.byKey(const Key('activity-order-w1')), findsOneWidget);
    expect(find.byKey(const Key('activity-order-w2')), findsOneWidget);

    // no schedule window and no duration snapshot: tiles stay honest em dashes
    final bare = FakeApi([
      Order(id: 'b1', status: OrderStatus.assigned, serviceTitle: 'Диагностика', slot: DateTime(2026, 12, 8, 10), street: 'ул. Достык, 5', apartment: '3', version: 2, specialistId: 'sp1'),
    ]);
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EmployeeActivityScreen(
        key: const Key('bare-activity'),
        api: bare,
        specialist: const Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true),
        initialMonth: DateTime(2026, 12, 8),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('activity-order-b1')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('activity-summary-free-value'))) as Text).data, '—');
    expect((t.widget(find.byKey(const Key('activity-summary-load-value'))) as Text).data, '—');
  });

  testWidgets('order detail renders the injected map builder only when the order carries a point', (t) async {
    final api = FakeApi([]);
    double? seenLat;
    double? seenLng;
    Order withPoint(double? lat, double? lng) => Order(
          id: 'm1',
          status: OrderStatus.confirmed,
          serviceTitle: 'Электрик',
          slot: DateTime(2026, 12, 8, 10),
          street: 'Абая 10',
          apartment: '25',
          version: 1,
          serviceId: 'svc1',
          orderNumber: 'Z-300001',
          latitude: lat,
          longitude: lng,
        );
    Future<void> pumpDetail(Order order) => t.pumpWidget(
          MaterialApp(
            theme: zangarLightTheme(),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: OrderScreen(
              order: order,
              api: api,
              orderMapBuilder: (context, lat, lng) {
                seenLat = lat;
                seenLng = lng;
                return Container(key: const Key('fake-order-map'), color: const Color(0xFFEEEEEE));
              },
            ),
          ),
        );

    await pumpDetail(withPoint(43.24, 76.89));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-map')), findsOneWidget);
    expect(find.byKey(const Key('fake-order-map')), findsOneWidget);
    expect(seenLat, 43.24);
    expect(seenLng, 76.89);

  });

  testWidgets('order detail without a stored point renders no map section', (t) async {
    final api = FakeApi([]);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrderScreen(
          order: Order(
            id: 'm2',
            status: OrderStatus.confirmed,
            serviceTitle: 'Электрик',
            slot: DateTime(2026, 12, 8, 10),
            street: 'Абая 10',
            apartment: '25',
            version: 1,
            serviceId: 'svc1',
            orderNumber: 'Z-300002',
          ),
          api: api,
          orderMapBuilder: (context, lat, lng) => Container(key: const Key('fake-order-map')),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-map')), findsNothing);
    expect(find.byKey(const Key('fake-order-map')), findsNothing);
  });

  testWidgets('invite form sends a phone invite and the team shows the pending badge', (t) async {
    final api = FakeApi([]);
    await pump(t, api, openQueue: false, size: const Size(400, 1000));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-invite')));
    await t.pumpAndSettle();
    expect(find.text('Пригласить специалиста'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-name')), 'Новый Мастер');
    // phone is required for an invite
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(find.text('Укажите номер телефона'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-phone')), '+77010000099');
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('inviteSpecialist:+77010000099'));
    expect(find.text('Приглашение отправлено'), findsOneWidget);
    // the employee profile offers a resend while the invite is pending
    await t.tap(find.text('Новый Мастер'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-invite-resend')), 120);
    await t.ensureVisible(find.byKey(const Key('employee-invite-resend')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-invite-status')), findsOneWidget);
    await t.tap(find.byKey(const Key('employee-invite-resend')));
    await t.pumpAndSettle();
    expect(api.calls, contains('resendInvite:sp-inv-3'));
  });

  testWidgets('specialist schedule screen saves personal hours; picker marks outside-hours specialists', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.confirmed, 'c1', 'Электрик')]); // slot 2026-12-08 10:00 (Tuesday)
    // 2026-12-08 is a Tuesday: sp1 works Mondays only, sp2 has no personal restriction.
    api.specialistScheduleData['sp1'] = [WorkDay(weekday: 1, start: '09:00', end: '18:00')];
    await pump(t, api, size: const Size(400, 1400));

    // employee profile -> personal schedule editor
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-schedule')), 100);
    await t.tap(find.byKey(const Key('employee-schedule')));
    await t.pumpAndSettle();
    expect(find.text('Рабочий график'), findsOneWidget);
    await t.tap(find.byKey(const Key('spec-day-on-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('spec-schedule-save')));
    await t.pumpAndSettle();
    expect(api.specialistScheduleSaves['sp1']?.map((d) => d.weekday), [1, 2]);
    expect(find.text('График сохранён.'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back'))); // back from the employee profile to the shell tabs
    await t.pumpAndSettle();

    // picker: sp1 is outside his hours for the Tuesday slot and cannot be picked
    // (the save above added Tuesday to the fake's data; restore the Monday-only restriction)
    api.specialistScheduleData['sp1'] = [WorkDay(weekday: 1, start: '09:00', end: '18:00')];
    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();
    // scrollUntilVisible fails here: the queue has two Scrollables (horizontal filters + list).
    await t.ensureVisible(find.byKey(const Key('queue-assign-c1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('queue-assign-c1')));
    await t.pumpAndSettle();
    expect(find.text('Не работает в это время'), findsOneWidget);
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    // The busy sp1 cannot be picked; preselection has moved to the free sp2.
    expect(t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed, isNotNull);
    await t.tap(find.byKey(const Key('pick-sp2')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed, isNotNull);
  });

  testWidgets('reviews screen lays out at 320 dp / 200% text in dark theme', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100010')]);
    api.feedbackById['done1'] = OrderFeedback(
      review: OrderReview(rating: 5, comment: 'Очень длинный комментарий отзыва клиента для проверки переноса текста', createdAt: DateTime(2026, 12, 9, 12)),
    );
    await pump(t, api, openQueue: false, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('open-reviews')),
      100,
      scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first,
    );
    await t.ensureVisible(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-reviews')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('review-card-done1')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-card-done1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
