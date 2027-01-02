import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'service_fixtures.dart' show FakeServices;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/orders_scope.dart';
import 'package:zangar_design/zangar_design.dart';

Order order(OrderStatus s, {String id = 'o1', DateTime? slot, String? sp, String title = 'Электрик', String number = ''}) =>
    Order(
      id: id,
      status: s,
      serviceTitle: title,
      slot: slot ?? DateTime(2026, 12, 8, 10),
      street: 'Абая 10',
      apartment: '25',
      note: 'Домофон 25',
      version: 1,
      specialistId: sp,
      specialistName: sp == null ? null : 'Ерлан',
      serviceId: 'svc1',
      orderNumber: number,
    );

const erlan = Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true);
const aida = Specialist(id: 'sp2', name: 'Аида', linked: false, active: true);

/// Server stand-in applying the real partner transitions; tests can force a race.
class FakeApi implements OrdersApi, DisputeOpeningApi, SpecialistTimeOffApi {
  List<DaysOff> daysOff = [];
  int daysOffLoads = 0;
  Object? daysOffError, addDaysOffError, removeDaysOffError;

  @override
  Future<List<DaysOff>> daysOffOf(String specialistId) async {
    daysOffLoads++;
    if (daysOffError != null) throw daysOffError!;
    return List.of(daysOff);
  }

  @override
  Future<void> addDaysOff(String specialistId, DateTime startsOn, DateTime endsOn) async {
    calls.add('addDaysOff:$specialistId:${startsOn.toIso8601String().substring(0, 10)}:${endsOn.toIso8601String().substring(0, 10)}');
    if (addDaysOffError != null) throw addDaysOffError!;
    daysOff.add(DaysOff(id: 'off${daysOff.length + 1}', startsOn: startsOn, endsOn: endsOn));
  }

  @override
  Future<void> removeDaysOff(String specialistId, String id) async {
    calls.add('removeDaysOff:$specialistId:$id');
    if (removeDaysOffError != null) throw removeDaysOffError!;
    daysOff.removeWhere((d) => d.id == id);
  }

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
        const TeamStats(
          activeEmployees: 0,
          completedOrders: 0,
          revenueTenge: 0,
          dailyCompleted: [],
          employees: [],
          busy: 0,
          free: 0,
          inactive: 0,
        );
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
  Future<Specialist> inviteSpecialist(
    String name, {
    required String phone,
    String? specialtyRu,
    String? specialtyKk,
    String? specialtyEn,
    int? experienceYears,
  }) async {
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
  Future<Specialist> addSpecialist(
    String name, {
    String? phone,
    String? specialtyRu,
    String? specialtyKk,
    String? specialtyEn,
    int? experienceYears,
  }) async {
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
  Future<Specialist> updateSpecialist(
    String id, {
    required String name,
    required bool active,
    required bool available,
    String? phone,
    String? specialtyRu,
    String? specialtyKk,
    String? specialtyEn,
    int? experienceYears,
  }) async {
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
  /// Orders whose review read fails while the others answer.
  final Set<String> feedbackFailIds = {};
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
  Future<Order> reschedule(String id, String slotStart, String reason) async {
    calls.add('reschedule:$id:$slotStart:$reason');
    final o = orders.firstWhere((x) => x.id == id);
    final moved = Order(
      id: o.id,
      status: o.status,
      serviceTitle: o.serviceTitle,
      slot: DateTime.parse(slotStart.substring(0, 19)),
      street: o.street,
      apartment: o.apartment,
      version: o.version + 1,
      specialistId: o.specialistId,
      specialistName: o.specialistName,
      serviceId: o.serviceId,
    );
    _put(moved);
    return moved;
  }

  void _put(Order o) => orders = [for (final x in orders) x.id == o.id ? o : x];

  @override
  Future<Order> act(String id, OrderAction a, {String? declineReason}) async {
    calls.add(
      declineReason != null ? '${a.name}:$id:$declineReason' : '${a.name}:$id',
    );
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
    if (feedbackFailIds.contains(id)) throw const OrdersApiException(500, 'internal');
    return feedbackById[id] ?? feedbackData;
  }

  Object? openDisputeError;

  @override
  Future<OrderDispute> openDispute(String id, {required String reason, required String description}) async {
    calls.add('openDispute:$id:$reason:$description');
    if (openDisputeError != null) throw openDisputeError!;
    final dispute = OrderDispute(
      id: 'new-dispute',
      reason: reason,
      description: description,
      status: DisputeStatus.open,
      createdAt: DateTime(2026, 12, 30, 15),
      openedBy: 'business',
    );
    feedbackById[id] = OrderFeedback(disputes: [dispute, ...(feedbackById[id] ?? feedbackData).disputes]);
    return dispute;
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
  Future<({ThreadMessage message, bool created})> partnerPostDisputeMessage(
    String bookingId,
    String disputeId, {
    required String id,
    required String body,
    List<String> photoIds = const [],
  }) async {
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
      photos: [
        for (final pid in photoIds)
          if (disputePhotos[pid] != null) disputePhotos[pid]!,
      ],
      createdAt: CityTime.now(),
    );
    thread.add(message);
    return (message: message, created: true);
  }

  @override
  Future<ThreadPhotoUploadTicket> partnerReserveDisputePhoto(
    String bookingId,
    String disputeId, {
    required String contentType,
    required int sizeBytes,
  }) async {
    calls.add('partnerReserveDisputePhoto:$disputeId');
    if (threadError != null) throw threadError!;
    final photo = ThreadPhoto(
      id: 'tp${++_threadPhotoSeq}',
      contentType: contentType,
      sizeBytes: sizeBytes,
      status: 'requested',
      createdAt: CityTime.now(),
    );
    disputePhotos[photo.id] = photo;
    return ThreadPhotoUploadTicket(
      photo: photo,
      uploadUrl: 'https://storage.test/put/dispute-photos/$disputeId/${photo.id}',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  Future<ThreadPhoto> partnerConfirmDisputePhoto(String bookingId, String disputeId, String photoId) async {
    calls.add('partnerConfirmDisputePhoto:$disputeId:$photoId');
    if (threadError != null) throw threadError!;
    final old = disputePhotos[photoId]!;
    final photo = ThreadPhoto(
      id: old.id,
      contentType: old.contentType,
      sizeBytes: old.sizeBytes,
      status: 'uploaded',
      createdAt: old.createdAt,
    );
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

Future<void> pump(
  WidgetTester t,
  FakeApi api, {
  Size size = const Size(400, 800),
  double textScale = 1,
  String lang = 'ru',
  Brightness brightness = Brightness.light,
  bool openQueue = true,
  FakeServices? services,
  /// Provides the orders API above the shell as the app does, which the hub's figures need.
  bool appScope = false,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      key: ObjectKey(api),
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      builder: (context, child) => appScope ? OrdersScope(api: api, child: child!) : child!,
      home: HomeShell(key: ObjectKey(api), api: api, services: services ?? FakeServices(), onSignOut: () {}),
    ),
  );
  await t.pumpAndSettle();
  if (openQueue) {
    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();
  }
}

/// Opens an order by tapping the card's heading: the card's lower half holds its own buttons.
Future<void> openCard(WidgetTester t, String id) => t.tapAt(t.getTopLeft(find.byKey(Key('order-$id'))) + const Offset(90, 30));
