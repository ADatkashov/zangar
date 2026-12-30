import '../booking/models.dart';
import 'package:zangar_design/zangar_design.dart';

/// Client-side view of the order-management contract (`/api/v1/me/orders`, see services/home-services/api/openapi.yaml).
/// Everything here is what the server said: the progress, the history, the actions and the documents are never derived on the phone.

enum OrdersTab { active, completed, cancelled }

/// Progress step codes in display order. `state` is done, current or upcoming; a step is done only when its server event exists.
class OrderStage {
  const OrderStage(this.code, this.state);
  final String code;
  final String state;
  bool get done => state == 'done';
  bool get current => state == 'current';
  static OrderStage fromJson(Map<String, dynamic> j) => OrderStage(j['code'] as String, j['state'] as String);
}

class OrderReviewBrief {
  const OrderReviewBrief(this.rating, this.published);
  final int rating;
  final bool published;
}

DateTime _wall(String iso) => CityTime.parse(iso);

DateTime? _wallOrNull(Object? v) => v is String ? _wall(v) : null;

BookingStatus orderStatus(String s) => switch (s) {
      'pending' => BookingStatus.pending,
      'confirmed' => BookingStatus.confirmed,
      'declined' => BookingStatus.declined,
      'cancelled' => BookingStatus.cancelled,
      'assigned' => BookingStatus.assigned,
      'accepted' => BookingStatus.accepted,
      'en_route' => BookingStatus.enRoute,
      'arrived' => BookingStatus.arrived,
      'in_progress' => BookingStatus.inProgress,
      'completed' => BookingStatus.completed,
      _ => throw FormatException('unknown status: $s'),
    };

class OrderCardData {
  const OrderCardData({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.tab,
    required this.serviceId,
    required this.serviceTitle,
    required this.category,
    required this.imageUrl,
    required this.slot,
    required this.slotEnd,
    required this.street,
    required this.apartment,
    required this.priceType,
    required this.priceFrom,
    required this.finalPrice,
    this.discountTenge = 0,
    required this.completedAt,
    required this.cancelledAt,
    required this.cancelReason,
    required this.masterName,
    required this.review,
    required this.stages,
    this.decisionDeadline,
    this.autoDeclined = false,
  });

  final String id;
  final String orderNumber;
  final BookingStatus status;
  final OrdersTab tab;
  final String serviceId;
  final String serviceTitle;
  final String? category;
  final String? imageUrl;
  final DateTime slot;
  final DateTime? slotEnd;
  final String street;
  final String apartment;
  final String? priceType;
  final int? priceFrom;
  final int? finalPrice;

  /// Promo discount on the agreed price; [finalPrice] minus it is what the client pays.
  final int discountTenge;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final String? cancelReason;
  final String? masterName;
  final OrderReviewBrief? review;
  final List<OrderStage> stages;

  /// Server decision deadline while pending (creation + 30 minutes); null otherwise.
  final DateTime? decisionDeadline;

  /// True when the system auto-declined this order past its decision deadline.
  final bool autoDeclined;

  String get address {
    final a = apartment.trim();
    return a.isEmpty || a == '-' ? street : '$street, $a';
  }

  static OrderCardData fromJson(Map<String, dynamic> j) {
    final r = j['review'] as Map<String, dynamic>?;
    return OrderCardData(
      id: j['id'] as String,
      orderNumber: (j['orderNumber'] as String?) ?? '',
      status: orderStatus(j['status'] as String),
      tab: switch (j['tab']) {
        'completed' => OrdersTab.completed,
        'cancelled' => OrdersTab.cancelled,
        _ => OrdersTab.active,
      },
      serviceId: j['serviceId'] as String,
      serviceTitle: (j['serviceTitle'] as String?) ?? '',
      category: j['category'] as String?,
      imageUrl: j['imageUrl'] as String?,
      slot: _wall(j['slot'] as String),
      slotEnd: _wallOrNull(j['slotEnd']),
      street: (j['street'] as String?) ?? '',
      apartment: (j['apartment'] as String?) ?? '',
      priceType: j['priceType'] as String?,
      priceFrom: (j['priceFrom'] as num?)?.toInt(),
      finalPrice: (j['finalPrice'] as num?)?.toInt(),
      discountTenge: (j['discountTenge'] as num?)?.toInt() ?? 0,
      completedAt: _wallOrNull(j['completedAt']),
      cancelledAt: _wallOrNull(j['cancelledAt']),
      cancelReason: j['cancelReason'] as String?,
      masterName: j['masterName'] as String?,
      review: r == null ? null : OrderReviewBrief((r['rating'] as num).toInt(), r['published'] == true),
      stages: [for (final s in (j['stages'] as List<dynamic>? ?? const [])) OrderStage.fromJson(s as Map<String, dynamic>)],
      decisionDeadline: _wallOrNull(j['decisionDeadline']),
      autoDeclined: j['autoDeclined'] == true,
    );
  }
}

class OrderCounts {
  const OrderCounts(this.active, this.completed, this.cancelled);
  final int active, completed, cancelled;
  static const zero = OrderCounts(0, 0, 0);
  int of(OrdersTab t) => switch (t) { OrdersTab.active => active, OrdersTab.completed => completed, OrdersTab.cancelled => cancelled };
  static OrderCounts fromJson(Map<String, dynamic> j) => OrderCounts((j['active'] as num).toInt(), (j['completed'] as num).toInt(), (j['cancelled'] as num).toInt());
}

class OrdersPage {
  const OrdersPage({required this.items, required this.total, required this.counts, required this.nextCursor});
  final List<OrderCardData> items;
  final int total;
  final OrderCounts counts;
  final String? nextCursor;
  static OrdersPage fromJson(Map<String, dynamic> j) => OrdersPage(
        items: [for (final c in j['items'] as List<dynamic>) OrderCardData.fromJson(c as Map<String, dynamic>)],
        total: (j['total'] as num).toInt(),
        counts: OrderCounts.fromJson(j['counts'] as Map<String, dynamic>),
        nextCursor: j['nextCursor'] as String?,
      );
}

/// One real event of the order (created, confirmed, master_assigned, en_route, ... see the server's `OrderEvent.code`).
class OrderEvent {
  const OrderEvent({required this.code, required this.status, required this.at, required this.role, required this.detail});
  final String code;
  final String? status;
  final DateTime at;
  final String? role;
  final String? detail;
  static OrderEvent fromJson(Map<String, dynamic> j) => OrderEvent(
        code: j['code'] as String,
        status: j['status'] as String?,
        at: _wall(j['at'] as String),
        role: j['role'] as String?,
        detail: j['detail'] as String?,
      );
}

class OrderActions {
  const OrderActions({this.cancel = false, this.reschedule = false, this.contact = false, this.confirmCompletion = false, this.dispute = false, this.review = false, this.estimatePending = false});
  final bool cancel, reschedule, contact, confirmCompletion, dispute, review, estimatePending;
  bool get any => cancel || reschedule;
  static OrderActions fromJson(Map<String, dynamic> j) => OrderActions(
        cancel: j['cancel'] == true,
        reschedule: j['reschedule'] == true,
        contact: j['contact'] == true,
        confirmCompletion: j['confirmCompletion'] == true,
        dispute: j['dispute'] == true,
        review: j['review'] == true,
        estimatePending: j['estimatePending'] == true,
      );
}

class OrderMasterInfo {
  const OrderMasterInfo({required this.name, required this.photoUrl, required this.specialty, required this.verified, required this.rating, required this.reviewCount});
  final String name;
  final String? photoUrl;
  final String? specialty;
  final bool verified;
  final double? rating;
  final int reviewCount;
  static OrderMasterInfo fromJson(Map<String, dynamic> j) => OrderMasterInfo(
        name: (j['name'] as String?) ?? '',
        photoUrl: j['photoUrl'] as String?,
        specialty: j['specialty'] as String?,
        verified: j['verified'] == true,
        rating: (j['rating'] as num?)?.toDouble(),
        reviewCount: (j['reviewCount'] as num?)?.toInt() ?? 0,
      );
}

/// A photo of the master's work. `kind` is before, during/process, after or evidence as the server stores it.
class OrderPhotoRef {
  const OrderPhotoRef({required this.id, required this.kind});
  final String id;
  final String kind;
  static OrderPhotoRef fromJson(Map<String, dynamic> j) => OrderPhotoRef(id: j['id'] as String, kind: (j['kind'] as String?) ?? 'evidence');
}

class ReviewPhotoData {
  const ReviewPhotoData({required this.id, required this.status});
  final String id;
  final String status;
}

/// The customer's own review as the server holds it. `published` is Control's decision: only published reviews change a public rating.
class OrderReviewData {
  const OrderReviewData({required this.id, required this.rating, required this.comment, required this.punctual, required this.quality, required this.tidy, required this.published, required this.photos});
  final String id;
  final int rating;
  final String? comment;
  final bool punctual, quality, tidy, published;
  final List<ReviewPhotoData> photos;
  static OrderReviewData fromJson(Map<String, dynamic> j) {
    final c = (j['criteria'] as Map<String, dynamic>?) ?? const {};
    return OrderReviewData(
      id: j['id'] as String,
      rating: (j['rating'] as num).toInt(),
      comment: j['comment'] as String?,
      punctual: c['punctual'] == true,
      quality: c['quality'] == true,
      tidy: c['tidy'] == true,
      published: j['published'] == true,
      photos: [for (final p in (j['photos'] as List<dynamic>? ?? const [])) ReviewPhotoData(id: (p as Map<String, dynamic>)['id'] as String, status: (p['status'] as String?) ?? 'uploaded')],
    );
  }
}

class OrderDispute {
  const OrderDispute({required this.id, required this.reason, required this.status});
  final String id;
  final String reason;
  final String status;
}

class OrderDetailData {
  const OrderDetailData({
    required this.card,
    required this.version,
    required this.note,
    required this.master,
    required this.events,
    required this.actions,
    required this.review,
    required this.completionConfirmedAt,
    required this.dispute,
    required this.photos,
    required this.problemPhotoCount,
  });
  final OrderCardData card;
  final int version;
  final String? note;
  final OrderMasterInfo? master;
  final List<OrderEvent> events;
  final OrderActions actions;
  final OrderReviewData? review;
  final DateTime? completionConfirmedAt;
  final OrderDispute? dispute;
  final List<OrderPhotoRef> photos;
  final int problemPhotoCount;

  static OrderDetailData fromJson(Map<String, dynamic> j) {
    final d = j['dispute'] as Map<String, dynamic>?;
    return OrderDetailData(
      card: OrderCardData.fromJson(j['card'] as Map<String, dynamic>),
      version: (j['version'] as num?)?.toInt() ?? 0,
      note: j['note'] as String?,
      master: j['master'] == null ? null : OrderMasterInfo.fromJson(j['master'] as Map<String, dynamic>),
      events: [for (final e in (j['events'] as List<dynamic>? ?? const [])) OrderEvent.fromJson(e as Map<String, dynamic>)],
      actions: OrderActions.fromJson((j['actions'] as Map<String, dynamic>?) ?? const {}),
      review: j['review'] == null ? null : OrderReviewData.fromJson(j['review'] as Map<String, dynamic>),
      completionConfirmedAt: _wallOrNull(j['completionConfirmedAt']),
      dispute: d == null ? null : OrderDispute(id: d['id'] as String, reason: d['reason'] as String, status: d['status'] as String),
      photos: [for (final p in (j['photos'] as List<dynamic>? ?? const [])) OrderPhotoRef.fromJson(p as Map<String, dynamic>)],
      problemPhotoCount: (j['problemPhotoCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// `type`: estimate | completion_act; `state`: available | not_issued. A document that does not exist is never shown as available.
class OrderDocument {
  const OrderDocument({required this.type, required this.available, required this.updatedAt, required this.total});
  final String type;
  final bool available;
  final DateTime? updatedAt;
  final int? total;
  static OrderDocument fromJson(Map<String, dynamic> j) => OrderDocument(
        type: j['type'] as String,
        available: j['state'] == 'available',
        updatedAt: _wallOrNull(j['updatedAt']),
        total: (j['total'] as num?)?.toInt(),
      );
}

class EstimateLineData {
  const EstimateLineData({required this.id, required this.title, required this.amount, required this.status, required this.note, required this.extra});
  final String id;
  final String title;
  final int amount;
  final String status;
  final String? note;
  final bool extra;
}

class EstimateDocumentData {
  const EstimateDocumentData({required this.orderNumber, required this.serviceTitle, required this.masterName, required this.issuedAt, required this.lines, required this.approvedTotal});
  final String orderNumber;
  final String serviceTitle;
  final String? masterName;
  final DateTime? issuedAt;
  final List<EstimateLineData> lines;
  final int approvedTotal;
  static EstimateDocumentData fromJson(Map<String, dynamic> j) => EstimateDocumentData(
        orderNumber: (j['orderNumber'] as String?) ?? '',
        serviceTitle: (j['serviceTitle'] as String?) ?? '',
        masterName: j['masterName'] as String?,
        issuedAt: _wallOrNull(j['issuedAt']),
        lines: [
          for (final l in (j['lines'] as List<dynamic>? ?? const []))
            EstimateLineData(
              id: (l as Map<String, dynamic>)['id'] as String,
              title: l['title'] as String,
              amount: (l['amountTenge'] as num).toInt(),
              status: (l['status'] as String?) ?? 'proposed',
              note: l['note'] as String?,
              extra: l['kind'] == 'extra',
            ),
        ],
        approvedTotal: (j['approvedTotal'] as num?)?.toInt() ?? 0,
      );
}
