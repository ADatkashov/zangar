/// One message of the client–specialist chat, as Control is allowed to see it.
typedef OrderChatLine = ({int seq, bool fromClient, String body, DateTime at});

typedef OrderChatPage = ({List<OrderChatLine> messages, bool hasMore});

/// Read access to an order's private chat. The server requires CHAT_REVIEW and a dispute or support request about the
/// order, and writes every read to the audit log, so this is only ever called on the operator's explicit request.
abstract interface class OrderChatReviewApi {
  Future<OrderChatPage> chat(String orderId, {int? before});
}

OrderChatPage parseOrderChat(Map<String, dynamic> j) => (
  messages: [
    for (final m in (j['messages'] as List<dynamic>).cast<Map<String, dynamic>>())
      (
        seq: m['seq'] as int,
        fromClient: m['authorRole'] == 'consumer',
        body: m['body'] as String,
        at: DateTime.parse(m['createdAt'] as String),
      ),
  ],
  hasMore: j['hasMore'] as bool? ?? false,
);
