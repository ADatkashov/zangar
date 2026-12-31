import 'package:flutter/foundation.dart';

import 'address_book.dart';

enum SupportCategory { order, payment, app, other }

@immutable
class SupportRequest {
  const SupportRequest({required this.id, required this.category, required this.message, required this.answered, required this.createdAt, this.reply, this.repliedAt});
  final String id;
  final SupportCategory category;
  final String message;
  final bool answered;
  final String? reply;
  final DateTime createdAt;
  final DateTime? repliedAt;
}

/// The server refused a new request: too many unanswered ones.
class SupportLimitReached implements Exception {
  const SupportLimitReached();
}

/// Server side (implemented by the Home Services HTTP backend, `/api/v1/me/support-requests`).
abstract interface class SupportApi {
  Future<List<SupportRequest>> listSupportRequests();

  /// [photoIds] are own thread photos already uploaded against [id] (attachments at creation, API 1.41.0).
  Future<SupportRequest> createSupportRequest(String id, SupportCategory category, String message, {List<String> photoIds = const []});
}

enum SupportSend { sent, tooShort, limit, failed }

/// The customer's own support requests and Control's replies. The server is the only store: nothing is kept on the phone.
class SupportCenter extends ChangeNotifier {
  SupportCenter({this._remote});

  static const minLength = 5;
  static const maxLength = 1000;

  final SupportApi? _remote;
  List<SupportRequest> _items = const [];
  bool _loading = false;
  bool _failed = false;
  bool _loaded = false;
  bool _again = false;
  int _session = 0; // bumped by clear(): a late answer of a previous account is dropped

  List<SupportRequest> get items => _items;

  /// The first load only: a later re-read is silent.
  bool get loading => _loading && !_loaded;

  bool get loadFailed => _failed;

  /// Replies the customer has not seen are not tracked: the list is simply the server's current state.
  /// A call while a load runs makes that load ask once more, so no change is missed.
  Future<void> load() async {
    final remote = _remote;
    if (remote == null) return;
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    final session = _session;
    notifyListeners();
    do {
      _again = false;
      try {
        final items = await remote.listSupportRequests();
        if (session != _session) return;
        _items = items;
        _failed = false;
        _loaded = true;
        // The list shows that the unanswered attempt arrived: the same words sent later are a new appeal.
        if (_items.any((r) => r.id == _unsent?.$2)) _unsent = null;
      } on Object {
        if (session != _session) return;
        _failed = true;
      }
    } while (_again);
    _loading = false;
    notifyListeners();
  }

  (String, String)? _unsent;

  /// [requestId] lets the caller reserve thread photos against the id before creation (same id is then used here).
  Future<SupportSend> send(SupportCategory category, String message, {String? requestId, List<String> photoIds = const []}) async {
    final text = message.trim();
    if (text.length < minLength || text.length > maxLength) return SupportSend.tooShort;
    final remote = _remote;
    if (remote == null) return SupportSend.failed;
    // A repeat of an attempt whose answer was lost goes under the same id, so the server keeps one appeal.
    final what = '${category.name}\n$text';
    final id = requestId ?? (_unsent?.$1 == what ? _unsent!.$2 : AddressBook.newId());
    if (requestId == null) _unsent = (what, id);
    try {
      final created = await remote.createSupportRequest(id, category, text, photoIds: photoIds);
      _unsent = null;
      _items = [created, ..._items.where((r) => r.id != created.id)];
    } on SupportLimitReached {
      return SupportSend.limit;
    } on Object {
      return SupportSend.failed;
    }
    notifyListeners();
    return SupportSend.sent;
  }

  void clear() {
    _session++;
    _unsent = null;
    _loading = false;
    _loaded = false;
    _items = const [];
    _failed = false;
    notifyListeners();
  }
}
