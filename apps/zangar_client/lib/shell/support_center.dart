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
  Future<SupportRequest> createSupportRequest(String id, SupportCategory category, String message);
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

  List<SupportRequest> get items => _items;
  bool get loading => _loading;
  bool get loadFailed => _failed;

  /// Replies the customer has not seen are not tracked: the list is simply the server's current state.
  Future<void> load() async {
    final remote = _remote;
    if (remote == null || _loading) return;
    _loading = true;
    notifyListeners();
    try {
      _items = await remote.listSupportRequests();
      _failed = false;
    } on Object {
      _failed = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<SupportSend> send(SupportCategory category, String message) async {
    final text = message.trim();
    if (text.length < minLength || text.length > maxLength) return SupportSend.tooShort;
    final remote = _remote;
    if (remote == null) return SupportSend.failed;
    try {
      final created = await remote.createSupportRequest(AddressBook.newId(), category, text);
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
    _items = const [];
    _failed = false;
    notifyListeners();
  }
}
