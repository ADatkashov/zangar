import '../checkout/checkout_api.dart' show PhotoTicket;

/// Which thread a screen is showing: a dispute of one order, or one support request.
sealed class ThreadRef {
  const ThreadRef();
}

/// The dispute thread between the customer and Control (the platform team).
final class DisputeThreadRef extends ThreadRef {
  const DisputeThreadRef(this.bookingId, this.disputeId);
  final String bookingId;
  final String disputeId;
}

/// The support thread of one support request.
final class SupportThreadRef extends ThreadRef {
  const SupportThreadRef(this.supportId);
  final String supportId;
}

/// One photo the server holds for a thread message (metadata only; the bytes are read through a short-lived URL).
class ThreadPhotoRef {
  const ThreadPhotoRef({
    required this.id,
    required this.contentType,
    required this.sizeBytes,
    required this.status,
  });
  final String id;
  final String contentType;
  final int sizeBytes;
  final String status; // requested | uploaded

  static ThreadPhotoRef fromJson(Map<String, dynamic> j) => ThreadPhotoRef(
    id: j['id'] as String,
    contentType: (j['contentType'] as String?) ?? '',
    sizeBytes: ((j['sizeBytes'] as num?) ?? 0).toInt(),
    status: (j['status'] as String?) ?? 'requested',
  );
}

/// One message of a dispute or support thread, as the server holds it. Author roles are only `consumer` and
/// `control`: there is deliberately no chat with the master.
class ThreadMessage {
  const ThreadMessage({
    required this.id,
    required this.authorRole,
    required this.body,
    required this.photos,
    required this.createdAt,
  });

  factory ThreadMessage.opening({
    required String id,
    required String body,
    required DateTime createdAt,
  }) => ThreadMessage(
    id: id,
    authorRole: 'consumer',
    body: body,
    photos: const [],
    createdAt: createdAt,
  );

  final String id;
  final String authorRole; // consumer | control
  final String body;
  final List<ThreadPhotoRef> photos;
  final DateTime createdAt;

  bool get mine => authorRole == 'consumer';

  static ThreadMessage fromJson(Map<String, dynamic> j) => ThreadMessage(
    id: j['id'] as String,
    authorRole: (j['authorRole'] as String?) ?? 'consumer',
    body: (j['body'] as String?) ?? '',
    photos: [
      for (final p in (j['photos'] as List<dynamic>? ?? const []))
        ThreadPhotoRef.fromJson(p as Map<String, dynamic>),
    ],
    createdAt: _wall(j['createdAt'] as String),
  );
}

DateTime _wall(String iso) {
  final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)').firstMatch(iso);
  if (m == null) throw FormatException('bad time: $iso');
  return DateTime(
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
    int.parse(m[4]!),
    int.parse(m[5]!),
  );
}

/// Server side of the dispute and support threads (Home Services API 1.27.0, Flyway V22).
/// Implemented by the HTTP backend; failures are `BookingApiException`s.
abstract interface class ThreadsApi {
  Future<List<ThreadMessage>> threadMessages(ThreadRef ref);

  /// Posts one message with a client-generated [id]; a retry with the same id replays the stored message.
  /// [photoIds] are own uploaded thread photos of this context (422 `invalid_photos` otherwise).
  Future<ThreadMessage> postThreadMessage(
    ThreadRef ref, {
    required String id,
    required String body,
    List<String> photoIds = const [],
  });

  /// Withdraws an open dispute (exactly once; the thread then freezes). Answers the new wire status.
  Future<String> cancelDispute(String bookingId, String disputeId);

  Future<PhotoTicket> reserveThreadPhoto(
    ThreadRef ref,
    String contentType,
    int sizeBytes,
  );
  Future<void> confirmThreadPhoto(ThreadRef ref, String photoId);

  /// A fresh short-lived read URL of an uploaded thread photo of this context.
  Future<String> threadPhotoUrl(ThreadRef ref, String photoId);
}
