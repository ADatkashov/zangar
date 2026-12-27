import 'package:flutter/foundation.dart';

import '../booking/models.dart';

/// One status change of the customer's own order made by someone else (partner, specialist, Control).
@immutable
class AppNotification {
  const AppNotification({required this.id, required this.bookingId, required this.serviceTitle, required this.status, required this.at, required this.read, this.action, this.orderNumber, this.street, this.apartment, this.detail});
  final int id;
  final String bookingId;
  final String serviceTitle;
  final String? action;
  final String? orderNumber;
  final String? street;
  final String? apartment;
  final String? detail;

  /// Null when the server reports a status this app version does not know: shown with a generic text, never guessed.
  final BookingStatus? status;
  final DateTime at;
  final bool read;

  static BookingStatus? parseStatus(String s) => switch (s) {
        'pending' => BookingStatus.pending,
        'confirmed' => BookingStatus.confirmed,
        'declined' => BookingStatus.declined,
        'cancelled' => BookingStatus.cancelled,
        'assigned' => BookingStatus.assigned,
        'accepted' => BookingStatus.accepted,
        'en_route' => BookingStatus.enRoute,
        'arrived' => BookingStatus.arrived,
        'in_progress' => BookingStatus.inProgress,
        'completed' => BookingStatus.completed,
        _ => null,
      };
}

class NotificationFeed {
  const NotificationFeed({required this.unread, required this.items});
  final int unread;
  final List<AppNotification> items;
}

/// Server side (implemented by the Home Services HTTP backend, `/api/v1/me/notifications`).
abstract interface class NotificationsApi {
  Future<NotificationFeed> notifications();
  Future<void> markNotificationsRead();
}

/// The notification feed and the unread count. Everything comes from the server; the read marker is stored there too, so it follows the
/// account to every device. Nothing is persisted on the phone.
class NotificationCenter extends ChangeNotifier {
  NotificationCenter({this._remote});

  final NotificationsApi? _remote;
  NotificationFeed _feed = const NotificationFeed(unread: 0, items: []);
  bool _loading = false;
  bool _failed = false;
  bool _loaded = false;
  bool _again = false;
  int _session = 0; // bumped by clear(): a late answer of a previous account is dropped

  int get unread => _feed.unread;
  List<AppNotification> get items => _feed.items;
  /// The first load only: a later re-read is silent.
  bool get loading => _loading && !_loaded;

  bool get loadFailed => _failed;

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
        final feed = await remote.notifications();
        if (session != _session) return;
        _feed = feed;
        _failed = false;
        _loaded = true;
      } on Object {
        if (session != _session) return;
        _failed = true;
      }
    } while (_again);
    _loading = false;
    notifyListeners();
  }

  /// Marks everything as read on the server first; the badge clears only after the server accepted it.
  Future<void> markAllRead() async {
    final remote = _remote;
    if (remote == null || _feed.unread == 0) return;
    try {
      await remote.markNotificationsRead();
    } on Object {
      return;
    }
    _feed = NotificationFeed(
      unread: 0,
      items: [for (final n in _feed.items) AppNotification(id: n.id, bookingId: n.bookingId, serviceTitle: n.serviceTitle, status: n.status, at: n.at, read: true, action: n.action, orderNumber: n.orderNumber, street: n.street, apartment: n.apartment, detail: n.detail)],
    );
    notifyListeners();
  }

  void clear() {
    _session++;
    _loading = false;
    _loaded = false;
    _feed = const NotificationFeed(unread: 0, items: []);
    _failed = false;
    notifyListeners();
  }
}
