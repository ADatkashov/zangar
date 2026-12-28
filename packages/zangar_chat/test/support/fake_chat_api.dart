// An in-memory chat server for the tests of this package and of the apps that use it.
import 'dart:async';

import 'package:zangar_chat/zangar_chat.dart';

/// The server's rules in memory: sequence numbers, idempotent sends, pages, markers. Tests only.
class FakeChatApi implements ChatApi {
  FakeChatApi({this.side = ChatSide.client, this.pageSize = 50});

  @override
  final ChatSide side;
  final int pageSize;
  final stored = <ChatMessage>[];
  bool canPost = true;
  ChatClosedReason? closedReason;
  int deliveredUpTo = 0;
  int readUpTo = 0;
  int markersFrom = 0;
  int myDelivered = 0;
  int myReadSeq = 0;

  /// Thrown by every call of that kind until cleared.
  ChatException? pageError;
  ChatException? sendError;

  /// Stores the message and then loses the answer, once.
  bool loseNextAnswer = false;
  Completer<void>? sendGate;

  final pages = <({int? before, int? after})>[];
  final attempts = <String>[];
  final receiptCalls = <({int? delivered, int? read})>[];
  int _seq = 0;

  ChatMessage add(String body, {ChatAuthor? author, DateTime? at, String? clientMessageId}) {
    final seq = ++_seq;
    final message = ChatMessage(
      id: 'id-$seq',
      clientMessageId: clientMessageId ?? 'c-$seq',
      seq: seq,
      author: author ?? side.peer,
      body: body,
      createdAt: at ?? DateTime(2026, 12, 27, 10, seq % 60),
    );
    stored.add(message);
    return message;
  }

  @override
  Future<ChatPage> page(String bookingId, {int? before, int? after}) async {
    pages.add((before: before, after: after));
    if (pageError != null) throw pageError!;
    late List<ChatMessage> rows;
    late bool more;
    if (after != null) {
      final all = stored.where((m) => m.seq! > after).toList();
      more = all.length > pageSize;
      rows = all.take(pageSize).toList();
    } else {
      final all = stored.where((m) => before == null || m.seq! < before).toList();
      more = all.length > pageSize;
      rows = more ? all.sublist(all.length - pageSize) : all;
    }
    return ChatPage(
      messages: rows,
      hasMore: more,
      canPost: canPost,
      closedReason: canPost ? null : closedReason,
      unread: stored.where((m) => m.author == side.peer && m.seq! > myReadSeq).length,
      deliveredUpTo: deliveredUpTo,
      readUpTo: readUpTo,
      markersFrom: markersFrom,
      myReadSeq: myReadSeq,
    );
  }

  @override
  Future<ChatMessage> send(String bookingId, {required String clientMessageId, required String body}) async {
    attempts.add(clientMessageId);
    if (sendGate != null) await sendGate!.future;
    if (sendError != null) throw sendError!;
    final old = stored.where((m) => m.clientMessageId == clientMessageId && m.author == side.author).firstOrNull;
    final message = old ?? add(body, author: side.author, clientMessageId: clientMessageId);
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const ChatException(0, 'offline');
    }
    return message;
  }

  @override
  Future<void> receipts(String bookingId, {int? delivered, int? read}) async {
    receiptCalls.add((delivered: delivered, read: read));
    if (delivered != null && delivered > myDelivered) myDelivered = delivered;
    if (read != null && read > myReadSeq) myReadSeq = read;
  }
}
