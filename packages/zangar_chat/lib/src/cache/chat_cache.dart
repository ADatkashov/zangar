import 'dart:convert';

import '../models/message.dart';
import '../models/page.dart';
import 'chat_store.dart';

/// What is kept of one thread for offline reading.
class CachedThread {
  const CachedThread({required this.page, required this.name, required this.orderNumber});
  final ChatPage page;
  final String name;
  final String orderNumber;
}

/// Offline copy of recent threads. Private: encrypted storage, the signed-in account only, bounded in size, wiped on
/// sign-out and on an account switch. A failing store only means there is no offline copy.
class ChatCache {
  ChatCache({required this.store, required this.account, this.maxThreads = 10, this.maxMessages = 100});

  final ChatStore store;

  /// Who is signed in; null: nothing is read or written.
  final String? Function() account;
  final int maxThreads;
  final int maxMessages;

  static const indexKey = 'zangar.chat.index';
  static String threadKey(String bookingId) => 'zangar.chat.thread.$bookingId';

  Future<void> _queue = Future.value();

  Future<T?> _run<T>(Future<T?> Function() action) {
    final result = _queue.then((_) => action()).then<T?>((v) => v, onError: (Object _) => null);
    _queue = result.then((_) {});
    return result;
  }

  /// Booking ids of the current account, most recently used last. Another account's threads are deleted first.
  Future<List<String>?> _index() async {
    final who = account();
    if (who == null) return null;
    final raw = await store.read(indexKey);
    if (raw == null) return [];
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final ids = [for (final id in json['threads'] as List<dynamic>) id as String];
      if (json['account'] == who) return ids;
      await _delete(ids);
    } on Object {
      await store.delete(indexKey);
    }
    return [];
  }

  Future<void> _delete(List<String> ids) async {
    for (final id in ids) {
      await store.delete(threadKey(id));
    }
    await store.delete(indexKey);
  }

  Future<void> _saveIndex(List<String> ids) => store.write(indexKey, jsonEncode({'account': account(), 'threads': ids}));

  Future<CachedThread?> read(String bookingId) => _run(() async {
    final ids = await _index();
    if (ids == null || !ids.contains(bookingId)) return null;
    final raw = await store.read(threadKey(bookingId));
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return CachedThread(
      name: j['name'] as String,
      orderNumber: j['orderNumber'] as String,
      page: ChatPage(
        messages: [for (final m in j['messages'] as List<dynamic>) ChatMessage.fromCache(m as Map<String, dynamic>)],
        hasMore: j['hasMore'] == true,
        canPost: j['canPost'] == true,
        closedReason: ChatClosedReason.parse(j['closedReason']),
        deliveredUpTo: j['deliveredUpTo'] as int,
        readUpTo: j['readUpTo'] as int,
        markersFrom: j['markersFrom'] as int? ?? 0,
        myReadSeq: j['myReadSeq'] as int,
      ),
    );
  });

  Future<void> write(String bookingId, CachedThread thread) => _run<Object>(() async {
    final ids = await _index();
    if (ids == null) return null;
    ids
      ..remove(bookingId)
      ..add(bookingId);
    while (ids.length > maxThreads) {
      await store.delete(threadKey(ids.removeAt(0)));
    }
    final page = thread.page;
    final all = page.messages;
    final kept = all.length > maxMessages ? all.sublist(all.length - maxMessages) : all;
    await _saveIndex(ids);
    await store.write(
      threadKey(bookingId),
      jsonEncode({
        'name': thread.name,
        'orderNumber': thread.orderNumber,
        'messages': [for (final m in kept) m.toCache()],
        'hasMore': page.hasMore || kept.length < all.length,
        'canPost': page.canPost,
        'closedReason': page.closedReason?.wire,
        'deliveredUpTo': page.deliveredUpTo,
        'readUpTo': page.readUpTo,
        'markersFrom': page.markersFrom,
        'myReadSeq': page.myReadSeq,
      }),
    );
    return null;
  });

  Future<void> remove(String bookingId) => _run<Object>(() async {
    final ids = await _index();
    await store.delete(threadKey(bookingId));
    if (ids != null && ids.remove(bookingId)) await _saveIndex(ids);
    return null;
  });

  /// Sign-out: nothing of the conversation stays on the phone, whoever signs in next.
  Future<void> clear() => _run<Object>(() async {
    final raw = await store.read(indexKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      await _delete([for (final id in json['threads'] as List<dynamic>) id as String]);
    } on Object {
      await store.delete(indexKey);
    }
    return null;
  });
}
