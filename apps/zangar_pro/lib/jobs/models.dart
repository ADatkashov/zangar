export 'dispute_model.dart';
export 'payment_model.dart';
/// Server state machine as the specialist sees it (services/home-services/api/openapi.yaml, `ProJob`).
/// The app never sets a status itself: it calls an action and shows what the server answers.
/// `cancelled` is last on purpose: progress comparisons use enum indexes.
enum JobStatus {
  assigned,
  accepted,
  enRoute,
  arrived,
  inProgress,
  completed,
  cancelled,
}

/// Actions of `/api/v1/pro/jobs/{id}/{action}`.
enum JobAction { accept, decline, depart, arrive, start, complete }

class Job {
  const Job({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.slot,
    this.slotEnd,
    this.startedAt,
    this.acceptedAt,
    this.enRouteAt,
    this.arrivedAt,
    required this.street,
    required this.apartment,
    this.note,
    required this.version,
    this.latitude,
    this.longitude,
    this.customerName,
    this.cancelReasonCategory,
    this.orderNumber,
    this.materialsNeeded = false,
  });

  final String id;
  final JobStatus status;
  final String serviceTitle;

  /// Almaty wall clock (the wire carries an offset; the UI shows the local time of the job).
  final DateTime slot;

  /// Slot end (start plus the booked duration, API 1.69.0); null on older servers.
  final DateTime? slotEnd;

  /// When the work started (latest in_progress booking event, API 1.70.0);
  /// null before start / on older servers. Drives the ref-33 elapsed chip.
  final DateTime? startedAt;

  /// Step timestamps from the booking events (API 1.71.0), shown under the
  /// progress stepper (ref 33); null before the step / on older servers.
  final DateTime? acceptedAt;
  final DateTime? enRouteAt;
  final DateTime? arrivedAt;
  final String street;
  final String apartment;
  final String? note;
  final int version;

  /// Customer-supplied map point, when the order carries one (the app shows it on a map and routes to the
  /// exact point, not a text search).
  final double? latitude;
  final double? longitude;

  /// Masked customer display name (B2: first name + surname initial), null when unset.
  final String? customerName;

  /// Structured cancellation category (B5); the consumer free text never reaches Pro.
  final String? cancelReasonCategory;

  /// Human order number (`Z-100001…`), shown in the job header; null on older servers.
  final String? orderNumber;

  /// The customer flagged that materials/work steps were noted (ref: материалы со слов клиента).
  final bool materialsNeeded;

  bool get hasMapPoint => latitude != null && longitude != null;

  String get address =>
      apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';

  /// What the specialist may do next. Mirrors the server state machine; the server remains the authority (409 invalid_state).
  List<JobAction> get nextActions => switch (status) {
    JobStatus.assigned => const [JobAction.accept, JobAction.decline],
    JobStatus.accepted => const [JobAction.depart, JobAction.decline],
    JobStatus.enRoute => const [JobAction.arrive],
    JobStatus.arrived => const [JobAction.start],
    JobStatus.inProgress => const [JobAction.complete],
    JobStatus.completed => const [],
    JobStatus.cancelled => const [],
  };
}

/// A platform-mediated call session (B2): neither side's phone number crosses the API.
class CallSession {
  const CallSession({
    required this.id,
    required this.bookingId,
    this.customerName,
    required this.status,
    required this.mode,
    this.expiresAt,
  });

  final String id;
  final String bookingId;
  final String? customerName;
  final String status;

  /// Provider honesty label: `mock` on DEV/TEST means no real call was placed.
  final String mode;
  final String? expiresAt;
}

/// The job left this specialist (declined and returned to the business). Not a [JobStatus].
class JobHandedBack {
  const JobHandedBack(this.id);
  final String id;
}

class JobsApiException implements Exception {
  const JobsApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  bool get notLinked => status == 403 && code == 'not_a_specialist';
  bool get deactivated => status == 403 && code == 'specialist_deactivated';

  /// Temporarily restricted by Control (ref 8, ADR-011); support stays available.
  bool get restricted => status == 403 && code == 'account_restricted';
  bool get amountMismatch =>
      status == 422 && code == 'estimate_amount_mismatch';
  bool get invalidSlot => status == 422 && code == 'invalid_slot';
  bool get supportLimit => status == 422 && code == 'support_limit';
  bool get offline => status == 0 && code == 'offline';
  bool get invalidState => status == 409 && code == 'invalid_state';
  bool get estimatePending => status == 409 && code == 'estimate_pending';
  bool get notFound => status == 404;
  bool get storageUnavailable => status == 503;
  bool get photoLimit => status == 409 && code == 'photo_limit';
  bool get photoExpired => status == 409 && code == 'photo_expired';
  bool get notUploaded => status == 409 && code == 'not_uploaded';

  @override
  String toString() => 'JobsApiException($status, $code, $correlationId)';
}

enum EstimateKind { estimate, extra }

enum EstimateStatus { proposed, approved, rejected, withdrawn }

/// A price the specialist proposed on site. Only the customer can approve or reject it; the server holds the truth.
class Estimate {
  const Estimate({
    required this.id,
    required this.kind,
    required this.title,
    required this.amountTenge,
    this.note,
    required this.status,
    this.lines = const [],
  });
  final String id;
  final EstimateKind kind;
  final String title;
  final int amountTenge;
  final String? note;
  final EstimateStatus status;
  final List<EstimateLine> lines;
}

enum EstimateLineKind { service, material }

/// Server bounds of an estimate (home-services `JobDtos` / `EstimateService`); checked here only to answer early.
const maxEstimateQty = 100000;
const maxUnitPriceTenge = 10000000;
const maxEstimateTotalTenge = 10000000;

/// Unit values as they are stored on the server; labels are localised where shown.
const unitPieces = 'шт';
const unitService = 'услуга';
const unitMetre = 'м';
const unitSet = 'компл.';
const estimateUnits = [unitPieces, unitService, unitMetre, unitSet];

/// Job times are Asia/Almaty wall clock (UTC+5, no daylight saving).
const jobUtcOffset = Duration(hours: 5);

/// One priced position of an estimate. Whole tenge only: total = qty * unitPriceTenge (checked by the server).
class EstimateLine {
  const EstimateLine({
    required this.kind,
    required this.title,
    required this.qty,
    required this.unit,
    required this.unitPriceTenge,
    this.id,
  });
  final String? id;
  final EstimateLineKind kind;
  final String title;
  final int qty;
  final String unit;
  final int unitPriceTenge;

  int get totalTenge => qty * unitPriceTenge;
}

/// The calling specialist's own profile as the server resolves it (company included). Rating counts published reviews only.
class ProMe {
  const ProMe({
    required this.name,
    required this.partnerName,
    required this.available,
    this.ratingAvg,
    required this.publishedReviews,
    required this.totalReviews,
    required this.completedJobs,
    this.specialtyRu,
    this.specialtyKk,
    this.specialtyEn,
    this.verified = false,
    this.experienceYears,
  });
  final String name;
  final String partnerName;
  final bool available;
  final double? ratingAvg;
  final int publishedReviews;
  final int totalReviews;
  final int completedJobs;

  /// Partner-editable specialty lines (API 1.46.0); null on older servers / until the company fills them.
  final String? specialtyRu;
  final String? specialtyKk;
  final String? specialtyEn;

  /// Profile verified by Control (PUT /control/specialists/{id}/verification); false on older servers.
  final bool verified;

  /// Partner-editable years of experience; null on older servers / until filled.
  final int? experienceYears;

  String? specialtyFor(String lang) => switch (lang) {
        'kk' => specialtyKk ?? specialtyRu,
        'en' => specialtyEn ?? specialtyRu,
        _ => specialtyRu,
      };
}

/// A customer's review of one of this specialist's completed jobs. No consumer identity is ever exposed.
class ProReview {
  const ProReview({
    required this.id,
    required this.bookingId,
    this.orderNumber,
    required this.serviceTitle,
    required this.rating,
    this.comment,
    this.punctual,
    this.quality,
    this.tidy,
    required this.published,
    required this.createdAt,
  });
  final String id;
  final String bookingId;
  final String? orderNumber;
  final String serviceTitle;
  final int rating;
  final String? comment;
  final bool? punctual;
  final bool? quality;
  final bool? tidy;
  final bool published;
  final DateTime createdAt;
}

/// One message of a dispute or support thread.
class ThreadMsg {
  const ThreadMsg({
    required this.id,
    required this.authorRole,
    required this.body,
    required this.createdAt,
  });
  final String id;
  final String authorRole;
  final String body;
  final DateTime createdAt;
}

/// One working day of the employing partner's schedule (weekday 1 = Monday; HH:mm Asia/Almaty).
/// Read-only for the specialist: the company owns the schedule in ZANGAR Business.
class ProScheduleDay {
  const ProScheduleDay({
    required this.weekday,
    required this.start,
    required this.end,
  });
  final int weekday;
  final String start;
  final String end;
}

/// A support request of this specialist (status mirrors the server: open / answered).
class SupportReq {
  const SupportReq({
    required this.id,
    required this.category,
    this.bookingId,
    required this.message,
    required this.status,
    this.reply,
    required this.createdAt,
  });
  final String id;
  final String category;
  final String? bookingId;
  final String message;
  final String status;
  final String? reply;
  final DateTime createdAt;

  bool get isOpen => status == 'open';
  bool get isAnswered => status == 'answered';
}

enum PhotoKind { before, after, evidence }

enum PhotoStatus { requested, uploaded }

/// Server-side record of a photo of the specialist's job. The bytes live in object storage; only the server marks `uploaded`.
class JobPhoto {
  const JobPhoto({
    required this.id,
    required this.kind,
    required this.status,
    required this.sizeBytes,
  });
  final String id;
  final PhotoKind kind;
  final PhotoStatus status;
  final int sizeBytes;
}

/// A reserved slot with the short-lived URL the bytes are sent to with HTTP PUT. The URL is a credential: never log or persist it.
class PhotoReservation {
  const PhotoReservation({
    required this.photo,
    required this.uploadUrl,
    required this.expiresAt,
  });
  final JobPhoto photo;
  final String uploadUrl;
  final DateTime expiresAt;
}
