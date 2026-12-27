import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../api/chat_api.dart';
import '../cache/chat_cache.dart';
import '../models/message.dart';
import '../models/page.dart';
import 'chat_receipts.dart';
import 'chat_thread.dart';
import 'uuid.dart';

enum ChatPhase { loading, ready, failed, revoked }

/// A one-off message for the person, shown once.
enum ChatNotice { rateLimited, full }

/// The state of one order's chat: what the server said plus what is still on its way there.
class ChatController extends ChangeNotifier {
  ChatController({required this.api, required this.cache, required this.bookingId, this.name = '', this.orderNumber = ''})
    : _receipts = ChatReceipts(api, bookingId);

  static const maxLength = 1000;

  final ChatApi api;
  final ChatCache cache;
  final String bookingId;

  /// Kept with the offline copy, so the header is complete without network.
  String name;
  String orderNumber;

  final ChatReceipts _receipts;
  final _thread = ChatThread();

  ChatPhase phase = ChatPhase.loading;
  bool offline = false;
  bool canPost = false;
  ChatClosedReason? closedReason;
  int unread = 0;
  bool hasMore = false;
  bool loadingOlder = false;
  bool olderFailed = false;
  ChatNotice? notice;
  int _deliveredUpTo = 0;
  int _readUpTo = 0;
  int _markersFrom = 0;
  int _myReadSeq = 0;

  bool _answered = false;
  bool _visible = false;
  bool _refreshing = false;
  bool _again = false;
  bool _disposed = false;
  Future<void> _sends = Future.value();

  List<ChatMessage> get messages => _thread.messages;

  bool isOwn(ChatMessage m) => m.author == api.side.author;

  OutgoingStatus statusOf(ChatMessage m) {
    final seq = m.seq;
    if (seq == null) return m.failed ? OutgoingStatus.failed : OutgoingStatus.sending;
    // Held with a previous specialist: the markers are about somebody else.
    if (seq < _markersFrom) return OutgoingStatus.sent;
    if (seq <= _readUpTo) return OutgoingStatus.read;
    return seq <= _deliveredUpTo ? OutgoingStatus.delivered : OutgoingStatus.sent;
  }

  /// The offline copy first, then the server.
  Future<void> open() async {
    final cached = await cache.read(bookingId);
    if (_disposed) return;
    if (cached != null && !_answered) {
      if (name.isEmpty) name = cached.name;
      if (orderNumber.isEmpty) orderNumber = cached.orderNumber;
      _thread.putAll(cached.page.messages);
      _apply(cached.page);
      hasMore = cached.page.hasMore;
      phase = ChatPhase.ready;
      _notify();
    }
    await refresh();
  }

  /// Re-reads the state and catches up with everything after the newest message held. Calls that overlap are folded
  /// into one more round.
  Future<void> refresh() async {
    if (_disposed || phase == ChatPhase.revoked) return;
    if (_refreshing) {
      _again = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _again = false;
        await _catchUp();
      } while (_again && !_disposed);
    } on ChatException catch (e) {
      _failed(e);
    } on FormatException {
      _failed(const ChatException(500, 'bad_answer'));
    } finally {
      _refreshing = false;
    }
    _notify();
  }

  Future<void> _catchUp() async {
    var after = _thread.lastSeq;
    while (true) {
      final page = await api.page(bookingId, after: after);
      if (_disposed || phase == ChatPhase.revoked) return;
      _thread.putAll(page.messages);
      _apply(page);
      // With `after`, hasMore means newer messages follow; the first load is about older ones.
      if (after == null) hasMore = page.hasMore;
      if (after == null || !page.hasMore || page.messages.isEmpty) break;
      after = page.messages.last.seq;
    }
    _answered = true;
    offline = false;
    phase = ChatPhase.ready;
    _save();
    unawaited(_report());
  }

  void _apply(ChatPage page) {
    canPost = page.canPost;
    closedReason = page.closedReason;
    unread = _visible ? 0 : page.unread;
    if (page.deliveredUpTo > _deliveredUpTo) _deliveredUpTo = page.deliveredUpTo;
    if (page.readUpTo > _readUpTo) _readUpTo = page.readUpTo;
    _markersFrom = page.markersFrom;
    if (page.myReadSeq > _myReadSeq) _myReadSeq = page.myReadSeq;
    _receipts.known(page.myReadSeq);
  }

  Future<void> loadOlder() async {
    final before = _thread.firstSeq;
    if (_disposed || loadingOlder || !hasMore || before == null || phase != ChatPhase.ready) return;
    loadingOlder = true;
    olderFailed = false;
    _notify();
    try {
      final page = await api.page(bookingId, before: before);
      if (_disposed || phase == ChatPhase.revoked) return;
      _thread.putAll(page.messages);
      hasMore = page.hasMore;
      offline = false;
    } on ChatException catch (e) {
      olderFailed = true;
      _failed(e);
    } finally {
      loadingOlder = false;
      _notify();
    }
  }

  /// Read receipts are sent only while this is true.
  void setVisible(bool value) {
    if (_visible == value) return;
    _visible = value;
    if (value) {
      unread = 0;
      unawaited(_report());
    }
  }

  Future<void> _report() async {
    final seq = messages.where((m) => m.stored && !isOwn(m)).lastOrNull?.seq;
    if (seq == null || phase == ChatPhase.revoked) return;
    await _receipts.report(seq, visible: _visible);
  }

  /// Shows the message at once and sends it. Returns false when there is nothing to send or nothing may be sent.
  bool send(String text) {
    final body = text.trim();
    if (body.isEmpty || body.length > maxLength || !canPost || phase == ChatPhase.revoked) return false;
    final message = ChatMessage(
      clientMessageId: newClientMessageId(),
      author: api.side.author,
      body: body,
      createdAt: CityTime.now(),
    );
    _thread.put(message);
    _save();
    _notify();
    _deliver(message);
    return true;
  }

  /// The same `clientMessageId` again: the server stores it once, whatever happened to the first attempt.
  void retry(String key) {
    final message = _thread[key];
    if (message == null || message.stored || !message.failed || !canPost) return;
    final again = message.copyWith(failed: false);
    _thread.put(again);
    _notify();
    _deliver(again);
  }

  /// One at a time, so the server receives messages in the order they were written.
  void _deliver(ChatMessage message) => _sends = _sends.then((_) async {
    if (_disposed || phase == ChatPhase.revoked) return;
    try {
      final stored = await api.send(bookingId, clientMessageId: message.clientMessageId, body: message.body);
      if (_disposed || phase == ChatPhase.revoked) return;
      _thread.put(stored);
      offline = false;
    } on Object catch (e) {
      if (_disposed) return;
      _thread.put(message.copyWith(failed: true));
      final error = e is ChatException ? e : const ChatException(500, 'bad_answer');
      if (error.rateLimited) notice = ChatNotice.rateLimited;
      if (error.full) notice = ChatNotice.full;
      _failed(error);
      if (error.closed) unawaited(refresh());
    }
    _save();
    _notify();
  });

  void _failed(ChatException e) {
    if (e.revoked) {
      _revoke();
      return;
    }
    if (e.offline) offline = true;
    if (phase == ChatPhase.loading) phase = ChatPhase.failed;
  }

  void _revoke() {
    phase = ChatPhase.revoked;
    canPost = false;
    unread = 0;
    hasMore = false;
    _thread.clear();
    unawaited(cache.remove(bookingId));
    _notify();
  }

  /// Try again after a failed first load.
  Future<void> reload() {
    phase = ChatPhase.loading;
    _notify();
    return refresh();
  }

  void _save() {
    if (_disposed || phase != ChatPhase.ready) return;
    unawaited(
      cache.write(
        bookingId,
        CachedThread(
          name: name,
          orderNumber: orderNumber,
          page: ChatPage(
            messages: messages,
            hasMore: hasMore,
            canPost: canPost,
            closedReason: closedReason,
            deliveredUpTo: _deliveredUpTo,
            readUpTo: _readUpTo,
            markersFrom: _markersFrom,
            myReadSeq: _myReadSeq,
          ),
        ),
      ),
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
