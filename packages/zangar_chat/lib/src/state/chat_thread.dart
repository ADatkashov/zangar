import '../models/message.dart';

/// The messages of one chat, without duplicates: stored ones by their server sequence, then the unsent ones in the
/// order they were written.
class ChatThread {
  final _messages = <String, ChatMessage>{};
  List<ChatMessage>? _ordered;

  List<ChatMessage> get messages => _ordered ??= _sort();

  List<ChatMessage> _sort() {
    final stored = [for (final m in _messages.values) if (m.stored) m]..sort((a, b) => a.seq!.compareTo(b.seq!));
    return [...stored, for (final m in _messages.values) if (!m.stored) m];
  }

  bool get isEmpty => _messages.isEmpty;

  int? get firstSeq => messages.where((m) => m.stored).firstOrNull?.seq;
  int? get lastSeq => messages.where((m) => m.stored).lastOrNull?.seq;

  ChatMessage? operator [](String key) => _messages[key];

  /// Adds or replaces. A stored message is never replaced by an unsent copy of itself.
  void put(ChatMessage message) {
    final old = _messages[message.key];
    if (old != null && old.stored && !message.stored) return;
    _messages[message.key] = message;
    _ordered = null;
  }

  void putAll(Iterable<ChatMessage> messages) => messages.forEach(put);

  void clear() {
    _messages.clear();
    _ordered = null;
  }
}
