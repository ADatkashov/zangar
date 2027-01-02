import 'message.dart';

/// Why nothing can be written now.
enum ChatClosedReason {
  completed,
  cancelled,
  declined,
  noSpecialist;

  static ChatClosedReason? parse(Object? wire) => switch (wire) {
    'completed' => completed,
    'cancelled' => cancelled,
    'declined' => declined,
    'no_specialist' => noSpecialist,
    _ => null,
  };

  String get wire => this == noSpecialist ? 'no_specialist' : name;
}

/// One answer of `GET .../chat` (schema `OrderChat`), oldest message first.
class ChatPage {
  const ChatPage({
    this.messages = const [],
    this.hasMore = false,
    this.canPost = false,
    this.closedReason,
    this.unread = 0,
    this.deliveredUpTo = 0,
    this.readUpTo = 0,
    this.markersFrom = 0,
    this.myReadSeq = 0,
  });

  final List<ChatMessage> messages;
  final bool hasMore;
  final bool canPost;
  final ChatClosedReason? closedReason;
  final int unread;

  /// The other side's app has received everything up to here.
  final int deliveredUpTo;

  /// The other side has read everything up to here.
  final int readUpTo;

  /// [deliveredUpTo] and [readUpTo] say nothing about messages before this sequence number: they were held with a
  /// previous specialist.
  final int markersFrom;
  final int myReadSeq;

  static ChatPage fromJson(Map<String, dynamic> j) => ChatPage(
    messages: [for (final m in j['messages'] as List<dynamic>) ChatMessage.fromJson(m as Map<String, dynamic>)],
    hasMore: j['hasMore'] == true,
    canPost: j['canPost'] == true,
    closedReason: ChatClosedReason.parse(j['closedReason']),
    unread: (j['unread'] as num?)?.toInt() ?? 0,
    deliveredUpTo: (j['deliveredUpTo'] as num?)?.toInt() ?? 0,
    readUpTo: (j['readUpTo'] as num?)?.toInt() ?? 0,
    markersFrom: (j['markersFrom'] as num?)?.toInt() ?? 0,
    myReadSeq: (j['myReadSeq'] as num?)?.toInt() ?? 0,
  );
}
