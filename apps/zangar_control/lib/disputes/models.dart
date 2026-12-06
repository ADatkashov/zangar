/// Mirrors the Home Services `DisputeView` as returned to Control. The app never decides a status: only the server does.
enum DisputeStatus { open, resolved, rejected }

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
  });

  final String id;
  final String bookingId;

  /// Wire value: price | quality | no_show | damage | other.
  final String reason;
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;

  bool get isOpen => status == DisputeStatus.open;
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
