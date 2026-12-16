import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'services_test.dart' show FakeServices;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/decline_screen.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_design/zangar_design.dart';

Order order(OrderStatus s, {String id = 'o1', DateTime? slot, String? sp, String title = 'Электрик', String number = ''}) => Order(
    id: id, status: s, serviceTitle: title, slot: slot ?? DateTime(2026, 12, 8, 10), street: 'Абая 10', apartment: '25', note: 'Домофон 25', version: 1,
    specialistId: sp, specialistName: sp == null ? null : 'Ерлан', serviceId: 'svc1', orderNumber: number);

const erlan = Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true);
const aida = Specialist(id: 'sp2', name: 'Аида', linked: false, active: true);

/// Server stand-in applying the real partner transitions; tests can force a race.
class FakeApi implements OrdersApi {
  Feed feedData = const Feed(unread: 0, items: []);
  bool feedRead = false;
  List<WorkDay> days = const [];
  Object? updateError;

  SpecialistStats? statsData;
  final Map<String, SpecialistStats> statsById = {};
  Object? statsError;

  @override
  Future<SpecialistStats> specialistStats(String specialistId) async {
    calls.add('specialistStats:$specialistId');
    if (statsError != null) throw statsError!;
    return statsById[specialistId] ??
        statsData ??
        SpecialistStats(specialistId: specialistId, completedOrders: 0, activeOrders: 0, publishedReviews: 0);
  }

  TeamStats? teamStatsData;
  DateTimeRange? lastTeamStatsRange;

  @override
  Future<TeamStats> teamStats(DateTime from, DateTime to) async {
    calls.add('teamStats');
    lastTeamStatsRange = DateTimeRange(start: from, end: to);
    return teamStatsData ??
        const TeamStats(activeEmployees: 0, completedOrders: 0, revenueTenge: 0, dailyCompleted: [], employees: [], busy: 0, free: 0, inactive: 0);
  }

  final Map<String, List<WorkDay>> specialistScheduleData = {};
  final specialistScheduleSaves = <String, List<WorkDay>>{};

  @override
  Future<List<WorkDay>> specialistSchedule(String specialistId) async {
    calls.add('specialistSchedule:$specialistId');
    return specialistScheduleData[specialistId] ?? const [];
  }

  @override
  Future<List<WorkDay>> saveSpecialistSchedule(String specialistId, List<WorkDay> days) async {
    calls.add('saveSpecialistSchedule:$specialistId');
    specialistScheduleSaves[specialistId] = days;
    specialistScheduleData[specialistId] = days;
    return days;
  }

  Object? callError;
  String? lastCallOrderId;

  @override
  Future<CallSession> requestCall(String orderId) async {
    calls.add('requestCall:$orderId');
    lastCallOrderId = orderId;
    if (callError != null) throw callError!;
    final order = orders.firstWhere((o) => o.id == orderId);
    return CallSession(
      id: 'call-1',
      bookingId: orderId,
      customerName: order.customerName,
      status: 'requested',
      mode: 'mock',
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  final invited = <String, String>{};

  @override
  Future<Specialist> inviteSpecialist(String name,
      {required String phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) async {
    calls.add('inviteSpecialist:$phone');
    if (team.any((person) => person.phone == phone)) {
      throw const OrdersApiException(409, 'specialist_already_exists');
    }
    final sp = Specialist(
      id: 'sp-inv-${team.length + 1}',
      name: name.trim(),
      linked: false,
      active: true,
      available: false,
      inviteStatus: 'pending',
      phone: phone,
      specialtyRu: specialtyRu,
      specialtyKk: specialtyKk,
      specialtyEn: specialtyEn,
      experienceYears: experienceYears,
    );
    invited[sp.id] = phone;
    team = [...team, sp];
    return sp;
  }

  @override
  Future<Specialist> resendInvite(String specialistId) async {
    calls.add('resendInvite:$specialistId');
    final current = team.firstWhere((person) => person.id == specialistId);
    final updated = Specialist(
      id: current.id,
      name: current.name,
      linked: current.linked,
      active: current.active,
      available: current.available,
      inviteStatus: 'pending',
      phone: current.phone,
      specialtyRu: current.specialtyRu,
      specialtyKk: current.specialtyKk,
      specialtyEn: current.specialtyEn,
      experienceYears: current.experienceYears,
    );
    team = [for (final person in team) person.id == specialistId ? updated : person];
    return updated;
  }

  @override
  Future<Specialist> addSpecialist(String name, {String? phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) async {
    calls.add('addSpecialist:$name');
    final sp = Specialist(
      id: 'sp-${team.length + 1}',
      name: name.trim(),
      linked: false,
      active: true,
      phone: phone,
      specialtyRu: specialtyRu,
      specialtyKk: specialtyKk,
      specialtyEn: specialtyEn,
      experienceYears: experienceYears,
    );
    team = [...team, sp];
    return sp;
  }

  @override
  Future<Specialist> updateSpecialist(String id,
      {required String name,
      required bool active,
      required bool available,
      String? phone,
      String? specialtyRu,
      String? specialtyKk,
      String? specialtyEn,
      int? experienceYears}) async {
    calls.add('updateSpecialist:$id:$name:$active:$available');
    if (updateError != null) throw updateError!;
    final current = team.firstWhere((x) => x.id == id);
    final u = Specialist(
      id: id,
      name: name,
      linked: current.linked,
      active: active,
      available: available,
      phone: phone ?? current.phone,
      specialtyRu: specialtyRu ?? current.specialtyRu,
      specialtyKk: specialtyKk ?? current.specialtyKk,
      specialtyEn: specialtyEn ?? current.specialtyEn,
      experienceYears: experienceYears ?? current.experienceYears,
    );
    team = [for (final x in team) x.id == id ? u : x];
    return u;
  }

  @override
  Future<List<WorkDay>> schedule() async => days;

  @override
  Future<List<WorkDay>> saveSchedule(List<WorkDay> d) async {
    calls.add('saveSchedule:${d.map((x) => '${x.weekday}@${x.start}-${x.end}').join(',')}');
    return days = d;
  }

  PartnerFinance financeData = const PartnerFinance(
    currency: 'KZT',
    todayRevenueTenge: 0,
    totalPayableTenge: 0,
    succeededPayments: 0,
    refundedTenge: 0,
  );
  Object? financeError;

  @override
  Future<PartnerFinance> financeSummary() async {
    // Not recorded in calls: the tile fetch is best-effort background load (like notifications()),
    // and exact-call assertions elsewhere describe user actions, not tile loads.
    if (financeError != null) throw financeError!;
    return financeData;
  }

  @override
  Future<Feed> notifications() async => feedData;

  @override
  Future<void> markNotificationsRead() async => feedRead = true;

  FakeApi(this.orders, {this.team = const [erlan, aida]});
  List<Order> orders;
  List<Specialist> team;
  Object? listError;
  Object? assignError;
  bool stale = false;
  Completer<void>? gate;
  OrderFeedback feedbackData = const OrderFeedback();
  final Map<String, OrderFeedback> feedbackById = {};
  Object? feedbackError;
  final calls = <String>[];

  int listCalls = 0;

  @override
  Future<List<Order>> list() async {
    listCalls++;
    if (listError != null) throw listError!;
    return orders;
  }

  @override
  Future<List<Specialist>> specialists() async => team;

  List<OrderEstimate> estimateData = const [];
  List<OrderSlot> slotData = const [];

  @override
  Future<List<OrderEstimate>> estimates(String id) async {
    calls.add('estimates:$id');
    return estimateData;
  }

  @override
  Future<List<OrderSlot>> slots(String serviceId, DateTime day) async => slotData;

  @override
  Future<Order> reschedule(String id, String slotStart) async {
    calls.add('reschedule:$id:$slotStart');
    final o = orders.firstWhere((x) => x.id == id);
    final moved = Order(id: o.id, status: o.status, serviceTitle: o.serviceTitle, slot: DateTime.parse(slotStart.substring(0, 19)), street: o.street, apartment: o.apartment, version: o.version + 1, specialistId: o.specialistId, specialistName: o.specialistName, serviceId: o.serviceId);
    _put(moved);
    return moved;
  }

  void _put(Order o) => orders = [for (final x in orders) x.id == o.id ? o : x];

  @override
  Future<Order> act(String id, OrderAction a, {String? declineReason, String? declineComment}) async {
    calls.add(declineReason != null ? '${a.name}:$id:$declineReason${declineComment != null ? ':$declineComment' : ''}' : '${a.name}:$id');
    if (gate != null) await gate!.future;
    final o = orders.firstWhere((x) => x.id == id);
    if (stale) {
      stale = false;
      _put(order(OrderStatus.cancelled, id: id));
      throw const OrdersApiException(409, 'invalid_state');
    }
    final next = switch (a) {
      OrderAction.confirm when o.canDecide => OrderStatus.confirmed,
      OrderAction.decline when o.canDecide => OrderStatus.declined,
      OrderAction.cancel when o.canCancel => OrderStatus.cancelled,
      _ => throw const OrdersApiException(409, 'invalid_state'),
    };
    final u = order(next, id: id, sp: o.specialistId);
    _put(u);
    return u;
  }

  List<OrderPhoto> photoList = const [];
  final viewed = <String>[];

  @override
  Future<List<OrderPhoto>> photos(String id) async {
    calls.add('photos:$id');
    return photoList;
  }

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    viewed.add(photoId);
    throw const OrdersApiException(503, 'storage_not_configured');
  }

  @override
  Future<OrderFeedback> feedback(String id) async {
    calls.add('feedback:$id');
    if (feedbackError != null) throw feedbackError!;
    return feedbackById[id] ?? feedbackData;
  }

  List<OrderEvent> eventData = const [];
  Object? eventsError;

  @override
  Future<List<OrderEvent>> events(String id) async {
    calls.add('events:$id');
    if (eventsError != null) throw eventsError!;
    return eventData;
  }

  List<PartnerDisputeItem> disputeListData = const [];
  Object? disputesError;

  @override
  Future<List<PartnerDisputeItem>> partnerDisputes({String? status}) async {
    calls.add('partnerDisputes:${status ?? 'all'}');
    if (disputesError != null) throw disputesError!;
    return disputeListData;
  }

  /// In-memory dispute threads keyed `<bookingId>:<disputeId>` (W6 client tests).
  final Map<String, List<ThreadMessage>> disputeThreads = {};
  final Map<String, ThreadPhoto> disputePhotos = {};
  int _threadPhotoSeq = 0;
  Object? threadError;

  String _threadKey(String bookingId, String disputeId) => '$bookingId:$disputeId';

  @override
  Future<List<ThreadMessage>> partnerDisputeMessages(String bookingId, String disputeId) async {
    calls.add('partnerDisputeMessages:$disputeId');
    if (threadError != null) throw threadError!;
    return List.of(disputeThreads[_threadKey(bookingId, disputeId)] ?? const []);
  }

  @override
  Future<({ThreadMessage message, bool created})> partnerPostDisputeMessage(String bookingId, String disputeId,
      {required String id, required String body, List<String> photoIds = const []}) async {
    calls.add('partnerPostDisputeMessage:$disputeId:$id');
    if (threadError != null) throw threadError!;
    final thread = disputeThreads.putIfAbsent(_threadKey(bookingId, disputeId), () => []);
    for (final m in thread) {
      if (m.id == id) return (message: m, created: false);
    }
    final message = ThreadMessage(
      id: id,
      authorRole: 'business',
      body: body,
      photos: [for (final pid in photoIds) if (disputePhotos[pid] != null) disputePhotos[pid]!],
      createdAt: DateTime.now(),
    );
    thread.add(message);
    return (message: message, created: true);
  }

  @override
  Future<ThreadPhotoUploadTicket> partnerReserveDisputePhoto(String bookingId, String disputeId, {required String contentType, required int sizeBytes}) async {
    calls.add('partnerReserveDisputePhoto:$disputeId');
    if (threadError != null) throw threadError!;
    final photo = ThreadPhoto(id: 'tp${++_threadPhotoSeq}', contentType: contentType, sizeBytes: sizeBytes, status: 'requested', createdAt: DateTime.now());
    disputePhotos[photo.id] = photo;
    return ThreadPhotoUploadTicket(photo: photo, uploadUrl: 'https://storage.test/put/dispute-photos/$disputeId/${photo.id}', expiresAt: DateTime.now().add(const Duration(hours: 1)));
  }

  @override
  Future<ThreadPhoto> partnerConfirmDisputePhoto(String bookingId, String disputeId, String photoId) async {
    calls.add('partnerConfirmDisputePhoto:$disputeId:$photoId');
    if (threadError != null) throw threadError!;
    final old = disputePhotos[photoId]!;
    final photo = ThreadPhoto(id: old.id, contentType: old.contentType, sizeBytes: old.sizeBytes, status: 'uploaded', createdAt: old.createdAt);
    disputePhotos[photoId] = photo;
    return photo;
  }

  @override
  Future<String> partnerDisputePhotoUrl(String bookingId, String disputeId, String photoId) async {
    calls.add('partnerDisputePhotoUrl:$disputeId:$photoId');
    if (threadError != null) throw threadError!;
    return 'https://storage.test/view/dispute-photos/$disputeId/$photoId';
  }

  @override
  Future<Order> assign(String id, String specialistId) async {
    calls.add('assign:$id:$specialistId');
    if (assignError != null) throw assignError!;
    final o = orders.firstWhere((x) => x.id == id);
    if (!o.canAssign) throw const OrdersApiException(409, 'invalid_state');
    final u = order(OrderStatus.assigned, id: id, sp: specialistId);
    _put(u);
    return u;
  }
}

Future<void> pump(WidgetTester t, FakeApi api, {Size size = const Size(400, 800), double textScale = 1, String lang = 'ru', Brightness brightness = Brightness.light, bool openQueue = true}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    key: ObjectKey(api),
    debugShowCheckedModeBanner: false,
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    localeResolutionCallback: (l, supported) => supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
    home: HomeShell(key: ObjectKey(api), api: api, services: FakeServices(), onSignOut: () {}),
  ));
  await t.pumpAndSettle();
  if (openQueue) {
    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets('overview shows real request totals and opens the existing order', (t) async {
    final api = FakeApi([
      order(OrderStatus.pending, id: 'new', title: 'Замена смесителя', number: 'Z-100001'),
      order(OrderStatus.confirmed, id: 'active', title: 'Установка розетки', number: 'Z-100002'),
      order(OrderStatus.completed, id: 'done', title: 'Покраска стен', number: 'Z-100003'),
      order(OrderStatus.cancelled, id: 'cancelled', title: 'Уборка', number: 'Z-100004'),
    ]);
    api.financeData = const PartnerFinance(
      currency: 'KZT',
      todayRevenueTenge: 156000,
      totalPayableTenge: 156000,
      succeededPayments: 3,
      refundedTenge: 0,
    );
    await pump(t, api, openQueue: false);
    for (final label in ['Новых заказов', 'В работе', 'Ожидают']) {
      final tile = find.ancestor(of: find.text(label), matching: find.byType(Container));
      expect(find.descendant(of: tile, matching: find.text('1')), findsWidgets, reason: label);
    }
    expect(find.text('Выручка'), findsOneWidget);
    expect(find.text('156\u00A0000 ₸'), findsOneWidget); // formatPrice groups with NBSP
    final pendingOrder = find.text('№Z-100001');
    await t.scrollUntilVisible(pendingOrder, 100);
    await t.pumpAndSettle();
    await t.tap(pendingOrder);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('action-confirm')), findsOneWidget);
    api.orders = [];
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    expect(find.text('Новых заявок нет'), findsOneWidget);

  });

  testWidgets('team: add a specialist, switch the shift, a refusal because of live jobs is explained', (t) async {
    final api = FakeApi([]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('add-specialist')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(find.text('Укажите имя.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-name')), 'Новый мастер');
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('addSpecialist:Новый мастер'));
    expect(find.text('Новый мастер'), findsOneWidget);
    await t.tap(find.byKey(const Key('specialist-sp1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-name')), findsOneWidget); // the card opens the employee profile
    await t.scrollUntilVisible(find.byKey(const Key('employee-edit')), 100);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-edit')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-available')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-available')));
    await t.pump();
    await t.scrollUntilVisible(find.byKey(const Key('specialist-save')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialist-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('updateSpecialist:sp1:Ерлан:true:false'));
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    expect(find.text('Не на смене'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    api.updateError = const OrdersApiException(409, 'has_live_jobs');
    await t.tap(find.byKey(const Key('specialist-sp2')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 100);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-error')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-error')), findsOneWidget);
    expect(find.textContaining('текущие заказы'), findsWidgets);
  });

  testWidgets('schedule: default Mon-Fri is only stored on save; a day off is dropped', (t) async {
    final api = FakeApi([]);
    await pump(t, api, size: const Size(400, 1400));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-schedule')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('day-on-5')));
    await t.pump();
    await t.tap(find.byKey(const Key('schedule-save')));
    await t.pumpAndSettle();
    expect(api.calls, contains('saveSchedule:1@09:00-18:00,2@09:00-18:00,3@09:00-18:00,4@09:00-18:00'));
    expect(find.text('График сохранён.'), findsOneWidget);
  });

  testWidgets('notifications tab lists server events in plain words and marks them read', (t) async {
    final api = FakeApi([])
      ..feedData = Feed(unread: 1, items: [FeedItem(id: 1, bookingId: 'o1', serviceTitle: 'Электрик', action: 'create', status: 'pending', at: DateTime(2026, 12, 8, 10), read: false)]);
    await pump(t, api, openQueue: false);
    await t.tap(find.byKey(const Key('tab-notifications')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
    expect(find.text('Новый заказ'), findsOneWidget);
    expect(find.text('Электрик'), findsWidgets);
    expect(find.byKey(const Key('notifications-mark-all')), findsOneWidget);
    expect(api.feedRead, isTrue);
    await t.tap(find.byKey(const Key('ntf-filter-company')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications-empty')), findsOneWidget); // no company-category source in the feed
    await t.tap(find.byKey(const Key('ntf-filter-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
  });

  testWidgets('assigned order shows the specialist estimates read-only and reschedules through the server grid', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])
      ..estimateData = const [OrderEstimate(id: 'e1', extra: false, title: 'Замена розетки', amountTenge: 5000, status: EstimateStatus.approved)]
      ..slotData = [OrderSlot(start: '2026-12-09T11:00:00+05:00', at: DateTime(2026, 12, 9, 11), available: true), OrderSlot(start: '2026-12-09T12:00:00+05:00', at: DateTime(2026, 12, 9, 12), available: false)];
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('estimate-e1')), 120);
    expect(find.text('Замена розетки'), findsOneWidget);
    expect(find.text('Согласовано на сумму: 5000 ₸'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('action-reschedule')));
    await t.tap(find.byKey(const Key('action-reschedule')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reschedule-time-row')));
    await t.pumpAndSettle();
    expect(t.widget<ChoiceChip>(find.byKey(const Key('slot-2026-12-09T12:00:00+05:00'))).onSelected, isNull);
    await t.tap(find.byKey(const Key('slot-2026-12-09T11:00:00+05:00')));
    await t.pump();
    await t.tap(find.byKey(const Key('reschedule-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('reschedule:o1:2026-12-09T11:00:00+05:00'));
  });

  testWidgets('estimate card opens the estimate detail and history header opens the chronology', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])
      ..estimateData = [
        OrderEstimate(
          id: 'e1',
          extra: false,
          title: 'Замена розетки',
          amountTenge: 5000,
          status: EstimateStatus.proposed,
          createdAt: DateTime(2026, 12, 8, 14, 32),
          lines: const [
            EstimateLine(id: 'l1', kind: 'service', title: 'Замена розетки', qty: 1, unit: 'шт', unitPriceTenge: 5000, lineTotalTenge: 5000, position: 0),
          ],
        ),
      ];
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('estimate-e1')), 120);
    await t.ensureVisible(find.byKey(const Key('estimate-e1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('estimate-e1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-detail-total')), findsOneWidget);
    expect(find.text('Детали сметы'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('history-open')), 120);
    await t.tap(find.byKey(const Key('history-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('history-order-card')), findsOneWidget);
    expect(find.byKey(const Key('history-comments-row')), findsOneWidget);
  });

  testWidgets('completed order shows the customer review and the report with the decision', (t) async {
    final api = FakeApi([order(OrderStatus.completed, sp: 'sp1')])
      ..feedbackData = OrderFeedback(
        review: OrderReview(rating: 4, comment: 'Быстро и аккуратно', createdAt: DateTime(2026, 12, 8, 12)),
        disputes: [OrderDispute(reason: 'price', description: 'Цена выше', status: DisputeStatus.resolved, resolution: 'Возврат', createdAt: DateTime(2026, 12, 8, 13))],
      );
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('feedback-review')), 120);
    expect(find.byKey(const Key('feedback-review')), findsOneWidget);
    expect(find.text('Быстро и аккуратно'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    expect(find.text('Цена'), findsOneWidget);
    expect(find.text('Решено в пользу клиента'), findsOneWidget);
    expect(find.text('Возврат'), findsOneWidget);
  });

  testWidgets('assigned order lists the uploaded photos; opening one asks for a fresh URL each time and says when storage is off', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])..photoList = const [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048)];
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('inline-photo-p1')), 100);
    await t.pumpAndSettle();
    expect(find.text('Фото с места работ'), findsOneWidget);
    // Inline thumb opens the full report (ref 27); each opening asks for a fresh URL.
    await t.tap(find.byKey(const Key('inline-photo-p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-photos-screen')), findsOneWidget);
    await t.tap(find.byKey(const Key('report-photo-p1')));
    await t.pumpAndSettle();
    expect(find.text('Не удалось открыть фото.'), findsOneWidget);
    await t.tap(find.text('Закрыть'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('report-photo-p1')));
    await t.pumpAndSettle();
    expect(find.text('Не удалось открыть фото.'), findsOneWidget);
    // Inline preview + report thumb + one fresh URL per opening.
    expect(api.viewed, ['p1', 'p1', 'p1', 'p1']);
  });

  testWidgets('completed order without feedback says so; failure offers a retry; open orders do not load feedback', (t) async {
    final api = FakeApi([order(OrderStatus.completed)])..feedbackError = const OrdersApiException(502, 'http_502');
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('feedback-failed')), findsOneWidget);
    api.feedbackError = null;
    await t.tap(find.byKey(const Key('feedback-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('feedback-none')), findsOneWidget);

    final open = FakeApi([order(OrderStatus.confirmed)]);
    await pump(t, open);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    expect(open.calls.where((c) => c.startsWith('feedback')), isEmpty);
  });

  testWidgets('queue: open orders first, status in text, loaded from the server', (t) async {
    final api = FakeApi([order(OrderStatus.completed, id: 'done', slot: DateTime(2026, 12, 7, 9)), order(OrderStatus.pending, id: 'new', slot: DateTime(2026, 12, 9, 9))]);
    await pump(t, api);
    expect(find.text('Ожидает решения'), findsOneWidget);
    expect(find.text('Выполнен'), findsOneWidget);
    expect(t.getTopLeft(find.byKey(const Key('order-new'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('order-done'))).dy));
  });

  testWidgets('queue decisions and assignment use the current server order', (t) async {
    final api = FakeApi([order(OrderStatus.pending)]);
    await pump(t, api);

    await t.tap(find.byKey(const Key('queue-decline-o1')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    await t.tap(find.byKey(const Key('decline-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('queue-confirm-o1')));
    await t.pumpAndSettle();
    expect(api.calls, ['confirm:o1']);
    expect(find.text('Подтверждена'), findsOneWidget);

    await t.tap(find.byKey(const Key('queue-assign-o1')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('pick-confirm'))).onPressed, isNotNull); // first free candidate preselected (ref 21)
    await t.tap(find.byKey(const Key('pick-sp2')));
    await t.pumpAndSettle();
    expect(api.calls, containsAll(<String>['specialistSchedule:sp1', 'specialistSchedule:sp2']));
    expect(api.calls.where((c) => c == 'assign:o1:sp2'), isEmpty);
    expect(find.text('Аккаунт не привязан'), findsOneWidget);
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('assign:o1:sp2'));
    expect(api.calls.indexOf('assign:o1:sp2'), greaterThan(api.calls.indexOf('specialistSchedule:sp2')));
    expect(find.text('Мастер назначен'), findsOneWidget);
  });

  testWidgets('empty, error with retry and not-a-partner states are explicit', (t) async {
    final api = FakeApi([]);
    await pump(t, api);
    expect(find.byKey(const Key('queue-empty')), findsOneWidget);
    final bad = FakeApi([])..listError = const OrdersApiException(502, 'http_502');
    await pump(t, bad);
    expect(find.byKey(const Key('queue-error')), findsOneWidget);
    bad
      ..listError = null
      ..orders = [order(OrderStatus.pending)];
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-o1')), findsOneWidget);
    final nobody = FakeApi([])..listError = const OrdersApiException(403, 'not_a_partner');
    await pump(t, nobody);
    expect(find.byKey(const Key('not-linked')), findsOneWidget);
  });

  testWidgets('pending: confirm shows the server status, then assign picks a specialist', (t) async {
    final api = FakeApi([order(OrderStatus.pending)]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map'))); // pending opens the incoming screen; details behind its map button
    await t.pumpAndSettle();
    expect(find.byKey(const Key('action-assign')), findsNothing); // cannot assign before confirming
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('confirm-sheet-title')), findsOneWidget);
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pumpAndSettle();
    // Ref 20: a successful confirm lands on the accepted screen first.
    expect(find.byKey(const Key('accepted-title')), findsOneWidget);
    expect(find.text('Заказ принят'), findsOneWidget);
    expect(find.byKey(const Key('accepted-to-order')), findsOneWidget);
    await t.tap(find.byKey(const Key('accepted-assign')));
    await t.pumpAndSettle();
    // The picker covers the order screen, so status assertions run after it closes.
    expect(find.text('Аккаунт не привязан'), findsOneWidget); // unlinked specialist is visibly marked
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('photos-o1')), 120);
    await t.pumpAndSettle();
    // History + stepper timeline load on open and reload after confirm (the
    // post-confirm events reload races the picker schedule loads, so only the
    // causal order is pinned: confirm before assign, schedules before assign).
    expect(api.calls.where((c) => c == 'events:o1'), hasLength(3));
    expect(api.calls.where((c) => c == 'confirm:o1'), hasLength(1));
    expect(api.calls, containsAll(<String>['specialistSchedule:sp1', 'specialistSchedule:sp2', 'assign:o1:sp1', 'estimates:o1', 'photos:o1']));
    expect(api.calls.indexOf('confirm:o1'), lessThan(api.calls.indexOf('assign:o1:sp1')));
    expect(api.calls.indexOf('specialistSchedule:sp1'), lessThan(api.calls.indexOf('assign:o1:sp1')));
    expect(api.calls.indexOf('assign:o1:sp1'), lessThan(api.calls.indexOf('photos:o1')));
    await t.scrollUntilVisible(find.byKey(const Key('order-status')), -200);
    expect(find.text('Мастер назначен'), findsOneWidget);
    expect(find.byKey(const Key('order-specialist')), findsOneWidget);
    expect(find.text('Заменить мастера'), findsOneWidget);
  });

  testWidgets('specialist busy: the message is shown and the status is unchanged', (t) async {
    final api = FakeApi([order(OrderStatus.confirmed)])..assignError = const OrdersApiException(409, 'specialist_busy');
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-assign')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-sp1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('order-message')), 120);
    expect(find.text('Мастер занят в это время. Выберите другого.'), findsOneWidget);
    expect(find.text('Подтверждена'), findsOneWidget);
  });

  testWidgets('decline and cancel ask for confirmation first', (t) async {
    final api = FakeApi([order(OrderStatus.pending), order(OrderStatus.assigned, id: 'o2', sp: 'sp1', slot: DateTime(2026, 12, 9, 10))]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-decline')));
    await t.pumpAndSettle();
    expect(api.calls, ['events:o1', 'events:o1']); // only the history + stepper timeline loads; decline is not sent before confirmation
    expect(find.text('Отказ от заказа'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const Key('decline-confirm'))).onPressed, isNotNull); // first reason preselected (ref 23)
    await t.scrollUntilVisible(find.byKey(const Key('decline-reason-other')), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-reason-other')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('decline-comment')), 100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, isNot(contains(startsWith('decline:')))); // «Другая причина» requires a comment
    expect(find.textContaining('Укажите комментарий'), findsOneWidget);
    await t.enterText(find.byKey(const Key('decline-comment')), 'Все заняты');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('decline-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('decline:o1:other:Все заняты'));
    expect(find.text('Отклонена'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('order-o2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cancel-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Отменена'), findsOneWidget);
    expect(find.byKey(const Key('action-cancel')), findsNothing);
  });

  testWidgets('decline screen: no overflow at 320dp/200% in ru and kk, light and dark', (t) async {
    final pending = Order(
      id: 'o1',
      status: OrderStatus.pending,
      serviceTitle: 'Замена смесителя',
      slot: DateTime(2026, 12, 8, 15),
      slotMinutes: 120,
      street: 'Алматы, ул. Абая, 150',
      apartment: '32',
      version: 1,
      serviceId: 'svc1',
      orderNumber: 'Z-100099',
      priceType: 'fixed',
      priceFrom: 18000,
      currency: 'KZT',
    );
    for (final lang in ['ru', 'kk']) {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        t.view.physicalSize = const Size(320, 640) * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: DeclineOrderScreen(order: pending),
        ));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$lang $brightness');
        expect(find.byKey(const Key('decline-confirm')), findsOneWidget);
        expect(find.byKey(const Key('decline-cancel')), findsOneWidget);
      }
    }
  });

  testWidgets('a double tap sends the action once', (t) async {
    final api = FakeApi([order(OrderStatus.pending)])..gate = Completer();
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pump();
    await t.tap(find.byKey(const Key('action-confirm')), warnIfMissed: false);
    await t.pump();
    expect(api.calls, ['events:o1', 'events:o1', 'confirm:o1']);
    api.gate!.complete();
    await t.pumpAndSettle();
  });

  testWidgets('stale order (changed elsewhere): reloads the truth and says so', (t) async {
    final api = FakeApi([order(OrderStatus.pending)])..stale = true;
    await pump(t, api);
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('incoming-open-map')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('order-message')), 200);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-message')), findsOneWidget);
    expect(find.text('Отменена'), findsOneWidget);
  });

  testWidgets('team tab lists specialists with the linked state; empty state is explicit', (t) async {
    final api = FakeApi([], team: [erlan, aida]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    expect(find.text('Ерлан'), findsOneWidget);
    expect(find.text('В ZANGAR Pro'), findsOneWidget);
    expect(find.text('Не подключён'), findsOneWidget);
    final none = FakeApi([], team: []);
    await pump(t, none);
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('team-empty')), findsOneWidget);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang, dark, 320dp at 200% text: no overflow on queue, order, assignment and team', (t) async {
      final api = FakeApi([order(OrderStatus.confirmed, sp: 'sp1')]);
      await pump(t, api, size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Электрик'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final assign = find.byKey(const Key('action-assign'));
      expect(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')), findsOneWidget);
      await t.scrollUntilVisible(assign, 100);
      await t.ensureVisible(assign);
      await t.pumpAndSettle();
      await t.tap(assign);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pick-confirm')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('pick-cancel')));
      await t.pumpAndSettle();
      await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-team')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
