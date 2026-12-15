/// Mirrors the Home Services dispute views as returned to Control. The app never decides a status: only the server does.
enum DisputeStatus { open, resolved, rejected, cancelled }

enum DisputeOutcome { resolved, rejected }

class Dispute {
  const Dispute({
    required this.id,
    required this.bookingId,
    required this.reason,
    required this.description,
    required this.status,
    this.resolution,
    required this.createdAt,
    this.resolvedAt,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.partnerName = '',
    this.specialistName,
    this.priceType,
    this.priceFrom,
    this.currency,
    this.slot,
    this.completedAt,
  });

  final String id;
  final String bookingId;

  /// Wire value: price | quality | no_show | damage | other.
  final String reason;
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  /// Order context from the Control queue projection; empty on older servers.
  /// No consumer identity is ever part of this contract.
  final String orderNumber;
  final String serviceTitle;
  final String partnerName;
  final String? specialistName;
  final String? priceType;
  final int? priceFrom;
  final String? currency;
  final DateTime? slot;
  final DateTime? completedAt;

  bool get isOpen => status == DisputeStatus.open;
}

/// One message in a dispute thread (consumer / pro / control authors).
class ThreadMessage {
  const ThreadMessage({
    required this.id,
    required this.authorRole,
    required this.body,
    required this.createdAt,
    this.photos = const [],
  });
  final String id;
  final String authorRole;
  final String body;
  final DateTime createdAt;
  final List<ThreadPhoto> photos;
}

class ThreadPhoto {
  const ThreadPhoto({
    required this.id,
    required this.contentType,
    required this.sizeBytes,
  });
  final String id;
  final String contentType;
  final int sizeBytes;
}

class ControlApiException implements Exception {
  const ControlApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  /// Not a Control account (missing role or audience).
  bool get forbidden => status == 403;

  /// The dispute was already decided (by another operator or an earlier tap).
  bool get alreadyDecided => status == 409;
  bool get notFound => status == 404;

  @override
  String toString() => 'ControlApiException($status, $code, $correlationId)';
}
