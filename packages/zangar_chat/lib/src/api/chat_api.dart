import '../models/message.dart';
import '../models/page.dart';

/// Which side of the conversation this app is.
enum ChatSide {
  client(ChatAuthor.consumer),
  specialist(ChatAuthor.specialist);

  const ChatSide(this.author);

  /// The author role of this app's own messages.
  final ChatAuthor author;

  ChatAuthor get peer => this == client ? ChatAuthor.specialist : ChatAuthor.consumer;
}

/// [status] 0: the server was not reached.
class ChatException implements Exception {
  const ChatException(this.status, this.code);
  final int status;
  final String code;

  bool get offline => status == 0;

  /// The order is not this person's, or no longer: the specialist was replaced.
  bool get revoked => status == 404;
  bool get rateLimited => status == 429;
  bool get closed => status == 409 && code == 'chat_closed';
  bool get full => status == 409 && code == 'chat_full';

  @override
  String toString() => 'ChatException($status, $code)';
}

/// The server side of one order's chat (operationIds `*OrderChat*`).
abstract interface class ChatApi {
  ChatSide get side;

  /// The latest page; [before] the older one; [after] what followed a message.
  Future<ChatPage> page(String bookingId, {int? before, int? after});

  Future<ChatMessage> send(String bookingId, {required String clientMessageId, required String body});

  Future<void> receipts(String bookingId, {int? delivered, int? read});
}
