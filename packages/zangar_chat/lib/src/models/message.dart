import 'package:zangar_design/zangar_design.dart' show CityTime;

enum ChatAuthor {
  consumer,
  specialist;

  static ChatAuthor parse(String wire) => ChatAuthor.values.byName(wire);
}

/// What is shown under an own message.
enum OutgoingStatus { sending, sent, delivered, read, failed }

/// One message: stored on the server ([id] and [seq] set) or still on this phone.
class ChatMessage {
  const ChatMessage({
    required this.clientMessageId,
    required this.author,
    required this.body,
    required this.createdAt,
    this.id,
    this.seq,
    this.failed = false,
  });

  final String? id;

  /// Chosen by the sender and kept across retries, so a repeat never stores a second message.
  final String clientMessageId;
  final int? seq;
  final ChatAuthor author;
  final String body;

  /// Wall clock of the service city.
  final DateTime createdAt;

  /// Only for a message that is not stored: the last attempt did not succeed.
  final bool failed;

  bool get stored => seq != null;

  /// Identity of the message whichever form it is in.
  String get key => '${author.name}|$clientMessageId';

  ChatMessage copyWith({bool? failed}) => ChatMessage(
    id: id,
    clientMessageId: clientMessageId,
    seq: seq,
    author: author,
    body: body,
    createdAt: createdAt,
    failed: failed ?? this.failed,
  );

  static ChatMessage fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    clientMessageId: j['clientMessageId'] as String,
    seq: (j['seq'] as num).toInt(),
    author: ChatAuthor.parse(j['authorRole'] as String),
    body: j['body'] as String,
    createdAt: CityTime.parse(j['createdAt'] as String),
  );

  /// The cache form. A stored message keeps the wall clock, so it needs no offset.
  Map<String, Object?> toCache() => {
    'id': ?id,
    'clientMessageId': clientMessageId,
    'seq': ?seq,
    'authorRole': author.name,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
  };

  /// A message that was still being sent when the app closed comes back as failed: only the person resends it.
  static ChatMessage fromCache(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String?,
    clientMessageId: j['clientMessageId'] as String,
    seq: (j['seq'] as num?)?.toInt(),
    author: ChatAuthor.parse(j['authorRole'] as String),
    body: j['body'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    failed: j['seq'] == null,
  );
}
