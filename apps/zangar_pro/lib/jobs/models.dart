/// Server state machine as the specialist sees it (services/home-services/api/openapi.yaml, `ProJob`).
/// The app never sets a status itself: it calls an action and shows what the server answers.
enum JobStatus { assigned, accepted, enRoute, arrived, inProgress, completed }

/// Actions of `/api/v1/pro/jobs/{id}/{action}`.
enum JobAction { accept, decline, depart, arrive, start, complete }

class Job {
  const Job({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.slot,
    required this.street,
    required this.apartment,
    this.note,
    required this.version,
  });

  final String id;
  final JobStatus status;
  final String serviceTitle;

  /// Almaty wall clock (the wire carries an offset; the UI shows the local time of the job).
  final DateTime slot;
  final String street;
  final String apartment;
  final String? note;
  final int version;

  String get address => apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';

  /// What the specialist may do next. Mirrors the server state machine; the server remains the authority (409 invalid_state).
  List<JobAction> get nextActions => switch (status) {
        JobStatus.assigned => const [JobAction.accept, JobAction.decline],
        JobStatus.accepted => const [JobAction.depart, JobAction.decline],
        JobStatus.enRoute => const [JobAction.arrive],
        JobStatus.arrived => const [JobAction.start],
        JobStatus.inProgress => const [JobAction.complete],
        JobStatus.completed => const [],
      };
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
  const Estimate({required this.id, required this.kind, required this.title, required this.amountTenge, this.note, required this.status});
  final String id;
  final EstimateKind kind;
  final String title;
  final int amountTenge;
  final String? note;
  final EstimateStatus status;
}

enum PhotoKind { before, after, evidence }

enum PhotoStatus { requested, uploaded }

/// Server-side record of a photo of the specialist's job. The bytes live in object storage; only the server marks `uploaded`.
class JobPhoto {
  const JobPhoto({required this.id, required this.kind, required this.status, required this.sizeBytes});
  final String id;
  final PhotoKind kind;
  final PhotoStatus status;
  final int sizeBytes;
}

/// A reserved slot with the short-lived URL the bytes are sent to with HTTP PUT. The URL is a credential: never log or persist it.
class PhotoReservation {
  const PhotoReservation({required this.photo, required this.uploadUrl, required this.expiresAt});
  final JobPhoto photo;
  final String uploadUrl;
  final DateTime expiresAt;
}
