import 'package:zangar_client/orders/work_report.dart';
import 'package:zangar_client/orders/problem_photos.dart';
import 'dart:async';

import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/checkout/checkout_api.dart' show PhotoTicket;
import 'package:zangar_client/orders/orders_api.dart';
import 'package:zangar_client/orders/orders_models.dart';

/// One order of the in-memory "server". Tests only: the app never sees this class, it sees what [FakeOrdersApi] returns.
class FakeOrder {
  FakeOrder(
    this.id, {
    this.number,
    this.status = BookingStatus.pending,
    this.title = 'Электрик',
    DateTime? slot,
    this.street = 'ул. Абая 1',
    this.master,
    this.finalPrice,
    this.cancelReason,
    this.review,
    List<String>? events,
    this.photos = const [],
    this.estimateLines = const [],
    this.confirmed = false,
    this.disputeOpen = false,
    this.disputeStatus,
    this.controlEvents = const {},
    this.decisionDeadline,
    this.autoDeclined = false,
  })  : slot = slot ?? DateTime(2026, 12, 7, 14),
        events = events ?? ['create'];
  final String id;
  String? number;
  BookingStatus status;
  final String title;
  DateTime slot;
  final String street;
  String? master;
  int? finalPrice;
  String? cancelReason;
  OrderReviewData? review;
  final List<String> events;
  List<OrderPhotoRef> photos;
  List<EstimateLineData> estimateLines;
  bool confirmed;
  bool disputeOpen;

  /// A decided or withdrawn report (open ones use [disputeOpen]).
  String? disputeStatus;

  /// Events the operator made.
  final Set<String> controlEvents;
  DateTime? decisionDeadline;
  bool autoDeclined;
}

BookingStatus _s(String s) => orderStatus(s);

/// In-memory implementation of the orders contract with the same rules the real server applies (tabs, search, paging, actions per status).
class FakeOrdersApi implements OrdersApi, ProblemPhotosApi, WorkReportApi {
  WorkReport report = const WorkReport();
  bool reportFails = false;

  @override
  Future<WorkReport> workReport(String orderId) async => reportFails ? throw Exception('offline') : report;

  var problemPhotos = <String>[];
  Object? problemPhotosError;

  @override
  Future<List<String>> problemPhotoIds(String orderId) async {
    if (problemPhotosError != null) throw problemPhotosError!;
    return problemPhotos;
  }

  @override
  Future<String> problemPhotoUrl(String orderId, String photoId) async {
    photoViews.add('problem-$photoId');
    return 'https://files.invalid/$photoId';
  }

  FakeOrdersApi([List<FakeOrder>? orders]) : orders_ = orders ?? [];
  final List<FakeOrder> orders_;

  // knobs
  Object? listError;
  Object? detailError;
  Object? actionError;
  Object? reviewError;
  Completer<void>? listGate;
  Completer<void>? reviewGate;
  Object? photoError;

  // call log
  int listCalls = 0;
  final cancels = <String>[];
  final reschedules = <DateTime>[];
  final confirms = <String>[];
  final decisions = <String>[];
  final reviews = <Map<String, Object?>>[];
  final reserved = <String>[];
  final confirmedPhotos = <String>[];
  final deletedPhotos = <String>[];
  final photoViews = <String>[];
  String? lastQuery;
  OrdersTab? lastTab;
  String? lastLang;

  static const _active = {BookingStatus.pending, BookingStatus.confirmed, BookingStatus.assigned, BookingStatus.accepted, BookingStatus.enRoute, BookingStatus.arrived, BookingStatus.inProgress};

  OrdersTab _tabOf(BookingStatus s) => _active.contains(s) ? OrdersTab.active : s == BookingStatus.completed ? OrdersTab.completed : OrdersTab.cancelled;

  List<OrderStage> _stages(BookingStatus s) {
    if (!_active.contains(s) && s != BookingStatus.completed) return const [];
    final master = switch (s) {
      BookingStatus.pending || BookingStatus.confirmed => 'master_waiting',
      BookingStatus.assigned || BookingStatus.accepted => 'master_assigned',
      BookingStatus.arrived => 'master_arrived',
      _ => 'master_en_route',
    };
    final masterDone = s == BookingStatus.inProgress || s == BookingStatus.completed;
    return [
      const OrderStage('accepted', 'done'),
      OrderStage(master, masterDone ? 'done' : 'current'),
      OrderStage('work', s == BookingStatus.inProgress ? 'current' : s == BookingStatus.completed ? 'done' : 'upcoming'),
      OrderStage('finish', s == BookingStatus.completed ? 'done' : 'upcoming'),
    ];
  }

  OrderCardData card(FakeOrder o) => OrderCardData(
        id: o.id,
        orderNumber: o.number ?? 'ZG-${o.id.toUpperCase()}',
        status: o.status,
        tab: _tabOf(o.status),
        serviceId: 'el',
        serviceTitle: o.title,
        category: 'Электрика',
        imageUrl: null,
        slot: o.slot,
        slotEnd: o.slot.add(const Duration(hours: 1)),
        street: o.street,
        apartment: '12',
        priceType: 'from',
        priceFrom: 8000,
        finalPrice: o.status == BookingStatus.completed ? o.finalPrice : null,
        completedAt: o.status == BookingStatus.completed ? DateTime(2026, 12, 7, 16) : null,
        cancelledAt: _tabOf(o.status) == OrdersTab.cancelled ? DateTime(2026, 12, 6, 10) : null,
        cancelReason: o.status == BookingStatus.cancelled ? o.cancelReason : null,
        masterName: o.master,
        review: o.review == null ? null : OrderReviewBrief(o.review!.rating, o.review!.published),
        stages: _stages(o.status),
        decisionDeadline: o.decisionDeadline,
        autoDeclined: o.autoDeclined,
      );

  @override
  Future<OrdersPage> orders({required OrdersTab tab, String? q, String? cursor, int limit = 20, required String lang}) async {
    listCalls++;
    lastQuery = q;
    lastTab = tab;
    lastLang = lang;
    if (listGate != null) await listGate!.future;
    if (listError != null) throw listError!;
    final all = orders_.where((o) => _tabOf(o.status) == tab).toList();
    final needle = q?.toLowerCase();
    final hit = needle == null ? all : all.where((o) => (o.number ?? 'ZG-${o.id}').toLowerCase().contains(needle) || o.title.toLowerCase().contains(needle)).toList();
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + limit).clamp(0, hit.length);
    int count(OrdersTab t) => orders_.where((o) => _tabOf(o.status) == t).length;
    return OrdersPage(
      items: [for (final o in hit.sublist(start, end)) card(o)],
      total: hit.length,
      counts: OrderCounts(count(OrdersTab.active), count(OrdersTab.completed), count(OrdersTab.cancelled)),
      nextCursor: end < hit.length ? '$end' : null,
    );
  }

  FakeOrder _one(String id) => orders_.firstWhere((o) => o.id == id, orElse: () => throw const BookingApiException(404, 'booking_not_found'));

  @override
  Future<OrderDetailData> orderDetail(String id, {required String lang}) async {
    lastLang = lang;
    if (detailError != null) throw detailError!;
    final o = _one(id);
    final s = o.status;
    final completed = s == BookingStatus.completed;
    final cancellable = {BookingStatus.pending, BookingStatus.confirmed, BookingStatus.assigned, BookingStatus.accepted}.contains(s);
    return OrderDetailData(
      card: card(o),
      version: 1,
      note: null,
      master: o.master == null ? null : OrderMasterInfo(name: o.master!, photoUrl: null, specialty: 'Электрик', verified: true, rating: 4.9, reviewCount: 12),
      events: [for (var i = 0; i < o.events.length; i++) OrderEvent(code: o.events[i], status: null, at: DateTime(2026, 12, 7, 9 + i), role: o.controlEvents.contains(o.events[i]) ? 'control' : null, detail: o.events[i] == 'cancel' ? o.cancelReason : o.events[i] == 'assign' ? o.master : null)],
      actions: OrderActions(
        cancel: cancellable,
        reschedule: cancellable,
        contact: o.master != null && {BookingStatus.assigned, BookingStatus.accepted, BookingStatus.enRoute, BookingStatus.arrived, BookingStatus.inProgress}.contains(s),
        confirmCompletion: completed && !o.confirmed && !o.disputeOpen,
        dispute: completed && !o.disputeOpen,
        review: completed && o.review == null,
        estimatePending: o.estimateLines.any((l) => l.status == 'proposed'),
      ),
      review: o.review,
      completionConfirmedAt: o.confirmed ? DateTime(2026, 12, 7, 17) : null,
      dispute: o.disputeOpen || o.disputeStatus != null ? OrderDispute(id: 'd1', reason: 'quality', status: o.disputeStatus ?? 'open') : null,
      photos: o.photos,
      problemPhotoCount: problemPhotos.length,
    );
  }

  @override
  Future<List<OrderDocument>> orderDocuments(String id) async {
    final o = _one(id);
    return [
      OrderDocument(type: 'estimate', available: o.estimateLines.isNotEmpty, updatedAt: null, total: o.estimateLines.isEmpty ? null : o.estimateLines.where((l) => l.status == 'approved').fold<int>(0, (a, l) => a + l.amount)),
      const OrderDocument(type: 'completion_act', available: false, updatedAt: null, total: null),
    ];
  }

  @override
  Future<EstimateDocumentData> estimateDocument(String id, {required String lang}) async {
    final o = _one(id);
    if (o.estimateLines.isEmpty) throw const BookingApiException(404, 'document_not_issued');
    return EstimateDocumentData(orderNumber: o.number ?? 'ZG-${o.id}', serviceTitle: o.title, masterName: o.master, issuedAt: null, lines: o.estimateLines, approvedTotal: o.estimateLines.where((l) => l.status == 'approved').fold<int>(0, (a, l) => a + l.amount));
  }

  @override
  Future<void> cancelOrder(String id, {String? reason, String? category}) async {
    if (actionError != null) throw actionError!;
    final o = _one(id);
    if (!{BookingStatus.pending, BookingStatus.confirmed, BookingStatus.assigned, BookingStatus.accepted}.contains(o.status)) throw const BookingApiException(409, 'invalid_state');
    cancels.add(category == null ? '$id:${reason ?? ''}' : '$id:${reason ?? ''}:$category');
    o.status = BookingStatus.cancelled;
    o.cancelReason = reason == null || reason.trim().isEmpty ? null : reason.trim();
    o.events.add('cancel');
  }

  @override
  Future<void> rescheduleOrder(String id, DateTime slot) async {
    if (actionError != null) throw actionError!;
    final o = _one(id);
    reschedules.add(slot);
    o.slot = slot;
    o.events.add('reschedule');
  }

  @override
  Future<void> confirmOrderCompletion(String id) async {
    if (actionError != null) throw actionError!;
    confirms.add(id);
    _one(id)
      ..confirmed = true
      ..events.add('completion_confirmed');
  }

  @override
  Future<String> workPhotoUrl(String orderId, String photoId) async {
    photoViews.add(photoId);
    if (photoError != null) throw photoError!;
    return 'https://storage.test/work/$photoId';
  }

  @override
  Future<OrderReviewData> submitOrderReview(String id, {required int rating, String? comment, required bool punctual, required bool quality, required bool tidy, List<String> photoIds = const []}) async {
    if (reviewGate != null) await reviewGate!.future;
    if (reviewError != null) throw reviewError!;
    final o = _one(id);
    if (o.review != null) throw const BookingApiException(409, 'already_reviewed');
    reviews.add({'rating': rating, 'comment': comment, 'punctual': punctual, 'quality': quality, 'tidy': tidy, 'photoIds': photoIds});
    final c = comment?.trim();
    return o.review = OrderReviewData(id: 'r1', rating: rating, comment: c == null || c.isEmpty ? null : c, punctual: punctual, quality: quality, tidy: tidy, published: false, photos: [for (final p in photoIds) ReviewPhotoData(id: p, status: 'uploaded')]);
  }

  int _photoSeq = 0;

  @override
  Future<PhotoTicket> reserveReviewPhoto(String contentType, int sizeBytes) async {
    if (photoError != null) throw photoError!;
    final id = 'rp${++_photoSeq}';
    reserved.add(id);
    return PhotoTicket(id: id, uploadUrl: 'https://storage.test/put/$id');
  }

  @override
  Future<void> confirmReviewPhoto(String id) async => confirmedPhotos.add(id);

  @override
  Future<void> deleteReviewPhoto(String id) async => deletedPhotos.add(id);

  @override
  Future<String> reviewPhotoUrl(String orderId, String photoId) async => 'https://storage.test/review/$photoId';
}

/// A completed order with the given review state.
FakeOrder completedOrder(String id, {bool reviewed = false, int? price = 15000}) => FakeOrder(
      id,
      status: _s('completed'),
      master: 'Ерлан С.',
      finalPrice: price,
      events: ['create', 'confirm', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete'],
      review: reviewed ? const OrderReviewData(id: 'r0', rating: 5, comment: 'Отлично', punctual: true, quality: true, tidy: false, published: false, photos: []) : null,
    );
