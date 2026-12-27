import 'package:flutter/foundation.dart';

import 'client_directory_api.dart';

/// Bridge between the clients list and the client card: remembers which clients are blocked (for the list badge)
/// and lets the card report a block/unblock back to the list.
class ClientDirectoryLink extends ChangeNotifier {
  ClientDirectoryLink(this.api);
  final ClientDirectoryApi api;

  final Set<String> _blocked = {};
  bool _loaded = false;
  bool _loading = false;

  int? _total;

  bool isBlocked(String subject) => _blocked.contains(subject);

  /// Number of blocked clients on the server; null until it has been read.
  int? get blockedTotal => _total;

  /// Loads the blocked subjects once (up to 100 most recent; the badge is a hint, the card is authoritative).
  Future<void> ensureLoaded() async {
    if (_loaded || _loading) return;
    _loading = true;
    try {
      final page = await api.blocked(limit: 100);
      _blocked
        ..clear()
        ..addAll(page.items.map((b) => b.subject));
      _total = page.total;
      _loaded = true;
    } on Object {
      // The badge is optional: on failure the list simply shows no indicator.
    }
    _loading = false;
    notifyListeners();
  }

  void setBlocked(String subject, bool blocked) {
    if (blocked ? _blocked.add(subject) : _blocked.remove(subject)) {
      final total = _total;
      if (total != null) _total = total + (blocked ? 1 : -1);
      notifyListeners();
    }
  }

  void reset() {
    _blocked.clear();
    _total = null;
    _loaded = false;
  }
}
