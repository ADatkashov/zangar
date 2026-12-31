import 'dart:async';

/// True when a failure is a connection problem (timeout / socket) rather than a server answer,
/// so screens can show the honest offline state instead of a generic server error.
bool isOfflineError(Object error) {
  if (error is TimeoutException) return true;
  final text = error.toString();
  return text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('Connection refused') ||
      text.contains('Network is unreachable');
}

/// Server state machine as the business sees it (services/home-services/api/openapi.yaml, `PartnerBookingRequest`).
/// The app never sets a status itself: it calls an action and shows what the server answers.
enum OrderStatus { pending, confirmed, declined, cancelled, assigned, accepted, enRoute, arrived, inProgress, completed }

enum OrderAction { confirm, decline, cancel }

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.slot,
    this.slotMinutes,
    required this.street,
    required this.apartment,
    this.note,
    required this.version,
    this.specialistId,
    this.specialistName,
    this.serviceId = '',
    this.orderNumber = '',
    this.urgent = false,
    this.materialsNeeded = false,
    this.problemPhotoCount = 0,
    this.priceType,
    this.priceFrom,
    this.currency,
    this.cancelledBy,
    this.latitude,
    this.longitude,
    this.decisionDeadline,
    this.cancelReasonCategory,
    this.customerName,
  });

  final String id;
  final OrderStatus status;
  final String serviceTitle;

  /// Almaty wall clock (the wire carries an offset; shown as the local time of the job).
  final DateTime slot;

  /// Duration snapshot copied from the service at creation (Flyway V35, W4);
  /// null on older servers. The busy-calendar timeline end is slot + slotMinutes,
  /// never a locally invented duration.
  final int? slotMinutes;
  final String street;
  final String apartment;
  final String? note;
  final int version;
  final String? specialistId;
  final String? specialistName;
  final String serviceId;

  /// Human order number (`Z-100001…`); empty when an older server does not send it.
  final String orderNumber;

  /// Flags the partner sees; they carry no price or arrival promise.
  final bool urgent;
  final bool materialsNeeded;

  /// Consumer problem photos attached to the order (Control also sees them).
  final int problemPhotoCount;

  /// Server price snapshot from creation (`fixed` | `from` | `negotiable` | `after_diagnostics`), whole tenge.
  /// Null on older servers. The client never computes or sends a price.
  final String? priceType;
  final int? priceFrom;
  final String? currency;

  /// Actor role of the cancellation event (`consumer` | `business` | `pro` | `control`), null until cancelled.
  /// The consumer's free-text reason is never exposed to the partner (server-side privacy rule).
  final String? cancelledBy;

  /// Customer point as stored at creation (city-box checked server-side); both null when the
  /// customer did not pin a point. Shown as a map in the order detail when present.
  final double? latitude;
  final double? longitude;

  /// Server decision deadline while pending (creation + 30 minutes, B1); null on older servers
  /// and once decided. The countdown is display-only — the server auto-declines past it.
  final DateTime? decisionDeadline;

  /// Structured cancellation category (B5), the only cancellation reason the partner side may see;
  /// the consumer's free text never reaches this app. Null until cancelled without a category.
  final String? cancelReasonCategory;

  /// Masked customer display name (B2: first name + surname initial), null when the customer
  /// set no profile name. A phone number is never part of the partner contract.
  final String? customerName;

  String get address => apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';

  bool get isOpen => status != OrderStatus.declined && status != OrderStatus.cancelled && status != OrderStatus.completed;

  /// Mirrors the server table; the server stays the authority (409 invalid_state).
  bool get canDecide => status == OrderStatus.pending;
  bool get canAssign => const {OrderStatus.confirmed, OrderStatus.assigned, OrderStatus.accepted}.contains(status);
  /// Mirrors the server table (RESCHEDULABLE); the server stays the authority.
  bool get canReschedule => serviceId.isNotEmpty && const {OrderStatus.pending, OrderStatus.confirmed, OrderStatus.assigned, OrderStatus.accepted}.contains(status);
  bool get canCancel => const {
        OrderStatus.pending,
        OrderStatus.confirmed,
        OrderStatus.assigned,
        OrderStatus.accepted,
        OrderStatus.enRoute,
      }.contains(status);
}

class Specialist {
  const Specialist({
    required this.id,
    required this.name,
    required this.linked,
    required this.active,
    this.available = true,
    this.inviteStatus,
    this.phone,
    this.specialtyRu,
    this.specialtyKk,
    this.specialtyEn,
    this.experienceYears,
  });
  final String id;
  final String name;

  /// A Keycloak account is linked (by invitation acceptance or by Control); an unlinked specialist cannot see jobs in the Pro app.
  final bool linked;

  /// B13 invitation state while unlinked (`pending` | `expired`), null once linked or never invited.
  final String? inviteStatus;
  final bool active;

  /// On shift: only an active AND available specialist can be assigned new jobs.
  final bool available;

  /// Partner-editable profile fields (all optional, null until filled in).
  final String? phone;
  final String? specialtyRu;
  final String? specialtyKk;
  final String? specialtyEn;
  final int? experienceYears;

  String? specialtyFor(String lang) => switch (lang) {
        'kk' => specialtyKk ?? specialtyRu,
        'en' => specialtyEn ?? specialtyRu,
        _ => specialtyRu,
      };
}

/// The customer's rating of a completed order. The wire carries no customer identity.
class OrderReview {
  const OrderReview({required this.rating, required this.comment, required this.createdAt, this.id = ''});
  final int rating;
  final String comment, id;
  final DateTime createdAt;
}

/// One entry of the partner-visible order history. Roles only - never a subject or an event detail.
class OrderEvent {
  const OrderEvent({required this.action, this.fromStatus, this.toStatus, required this.actorRole, required this.at});
  final String action;
  final String? fromStatus;
  final String? toStatus;
  final String actorRole;
  final DateTime at;
}

/// A dispute on one of the company's bookings, as listed partner-wide (no customer identity).
class PartnerDisputeItem {
  const PartnerDisputeItem({
    required this.id,
    required this.bookingId,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.slot,
    required this.reason,
    required this.description,
    required this.status,
    this.resolution,
    required this.createdAt,
    this.resolvedAt,
  });
  final String id;
  final String bookingId;
  final String orderNumber;
  final String serviceTitle;
  final DateTime? slot;
  final String reason;
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;
}

/// The company's finance over its settlement legs (`GET /partner/finance/summary`, API 1.44.0):
/// payable minus clawback (refunds), today in Asia/Almaty and all-time. Simulated-ledger sums until a
/// real PSP settles for real; always server-computed, never client-supplied.
class PartnerFinance {
  const PartnerFinance({
    required this.currency,
    this.todayAverageTenge,
    required this.todayRevenueTenge,
    required this.totalPayableTenge,
    required this.succeededPayments,
    required this.refundedTenge,
  });

  final String currency;
  final int? todayAverageTenge;
  final int todayRevenueTenge;
  final int totalPayableTenge;
  final int succeededPayments;
  final int refundedTenge;
}

///Aggregates of one specialist computed by the server from stored rows (B11):
/// completed/live jobs and Control-published reviews on completed jobs.
class SpecialistStats {
  const SpecialistStats({required this.specialistId, required this.completedOrders, required this.activeOrders, required this.publishedReviews, this.ratingAvg});
  final String specialistId;
  final int completedOrders;
  final int activeOrders;
  final int publishedReviews;

  /// Mean of published reviews rounded to one decimal; null without any.
  final double? ratingAvg;
}

/// `GET /partner/team-stats` for an inclusive Asia/Almaty day range (ref 52).
class TeamStats {
  const TeamStats({
    required this.activeEmployees,
    required this.completedOrders,
    required this.revenueTenge,
    required this.dailyCompleted,
    required this.employees,
    required this.busy,
    required this.free,
    required this.inactive,
    this.ratingAvg,
  });
  final int activeEmployees;
  final int completedOrders;
  final int? revenueTenge; // null: the role may not see money
  final double? ratingAvg;

  /// One count per day in ascending order including zeros.
  final List<int> dailyCompleted;
  final List<TeamEmployeeStats> employees;
  final int busy;
  final int free;
  final int inactive;
}

class TeamEmployeeStats {
  const TeamEmployeeStats({required this.id, required this.completed, required this.published, this.rating});
  final String id;
  final int completed;
  final int published;
  final double? rating;
}

enum DisputeStatus { open, resolved, rejected, cancelled }

/// A customer report on a completed order and Control's decision, as the partner sees it (no customer identity).
class OrderDispute {
  const OrderDispute({this.id = '', required this.reason, required this.description, required this.status, this.resolution, required this.createdAt, this.resolvedAt});
  final String id;
  final String reason; // price | quality | no_show | damage | other
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;
}

/// One photo attached to a dispute-thread message (`ThreadPhotoView`): metadata
/// only — the bytes are read through a fresh short-lived URL per view.
class ThreadPhoto {
  const ThreadPhoto({required this.id, required this.contentType, required this.sizeBytes, required this.status, required this.createdAt});
  final String id;
  final String contentType;
  final int sizeBytes;
  final String status; // requested | uploaded
  final DateTime createdAt;
}

/// One dispute-thread message (`ThreadMessageView`); [authorRole] is
/// consumer | business | pro | control. No author identity crosses the wire.
class ThreadMessage {
  const ThreadMessage({required this.id, required this.authorRole, required this.body, required this.photos, required this.createdAt});
  final String id;
  final String authorRole;
  final String body;
  final List<ThreadPhoto> photos;
  final DateTime createdAt;
}

/// A reserved thread photo (`ThreadPhotoUpload`): the presigned [uploadUrl] is
/// a credential — PUT the bytes there, then confirm; never log or store it.
class ThreadPhotoUploadTicket {
  const ThreadPhotoUploadTicket({required this.photo, required this.uploadUrl, required this.expiresAt});
  final ThreadPhoto photo;
  final String uploadUrl;
  final DateTime expiresAt;
}

class OrderFeedback {
  const OrderFeedback({this.review, this.disputes = const []});
  final OrderReview? review;
  final List<OrderDispute> disputes;
  bool get isEmpty => review == null && disputes.isEmpty;
}

class OrdersApiException implements Exception {
  const OrdersApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  bool get notPartner => status == 403 && code == 'not_a_partner';
  bool get invalidState => status == 409 && code == 'invalid_state';
  bool get slotConflict => status == 409 && (code == 'slot_taken' || code == 'specialist_busy');
  bool get notFound => status == 404;
  bool get estimateRequired => status == 409 && code == 'estimate_required';
  bool get hasLiveJobs => status == 409 && code == 'has_live_jobs';

  @override
  String toString() => 'OrdersApiException($status, $code, $correlationId)';
}

/// An uploaded photo of an order. The bytes stay in private storage; they are read through a short-lived URL.
class OrderPhoto {
  const OrderPhoto({required this.id, required this.kind, required this.sizeBytes});
  final String id;
  final String kind; // before | after | evidence
  final int sizeBytes;
}

enum EstimateStatus { proposed, approved, rejected, withdrawn }

/// One line of an estimate (`EstimateLineView`): a work or material row.
class EstimateLine {
  const EstimateLine({required this.id, required this.kind, required this.title, required this.qty, required this.unit, required this.unitPriceTenge, required this.lineTotalTenge, required this.position});
  final String id;
  final String kind; // service | material
  final String title;
  final int qty;
  final String unit;
  final int unitPriceTenge;
  final int lineTotalTenge;
  final int position;
}

/// A price the specialist proposed on site (`estimate`) or additional work (`extra`); the customer decides. Read-only for the partner.
class OrderEstimate {
  const OrderEstimate({required this.id, required this.extra, required this.title, required this.amountTenge, required this.status, this.note, this.lines = const [], this.createdAt, this.decidedAt});
  final String id;
  final bool extra;
  final String title;
  final int amountTenge;
  final EstimateStatus status;
  final String? note;
  final List<EstimateLine> lines;
  final DateTime? createdAt;
  final DateTime? decidedAt;
}

/// One grid slot of a day. [start] is the wire value (with the Almaty offset) that must be sent back unchanged.
class OrderSlot {
  const OrderSlot({required this.start, required this.at, required this.available});
  final String start;
  final DateTime at;
  final bool available;
}

/// A platform-mediated call session (B2). [mode] is the provider honesty label: `mock` on DEV
/// means no real call was placed. No phone number exists on this type by design.
class CallSession {
  const CallSession({required this.id, required this.bookingId, this.customerName, required this.status, required this.mode, required this.expiresAt});
  final String id;
  final String bookingId;
  final String? customerName;
  final String status;
  final String mode;
  final DateTime expiresAt;
}

/// One working day of the partner (1 = Monday .. 7 = Sunday); times are HH:mm in Asia/Almaty.
class WorkDay {
  const WorkDay({required this.weekday, required this.start, required this.end});
  final int weekday;
  final String start;
  final String end;
}
