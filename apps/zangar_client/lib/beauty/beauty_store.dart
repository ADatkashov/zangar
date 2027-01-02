import 'package:flutter/widgets.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../checkout/location.dart';
import '../orders/orders_models.dart' show OrdersTab;

/// The Beauty client and the signed-in client's visits, notices and favourite salons. Screens read it; it
/// knows no screens.
class BeautyStore extends ChangeNotifier {
  BeautyStore(this.api, {this.location = const SystemLocationSource()});

  final ClientBeautyApi api;
  final LocationSource location;

  List<ClientAppointment> _appointments = const [];
  int _pages = 1;
  bool _hasMore = false;
  bool _loadingMore = false;
  List<SalonCard>? _favorites;
  BeautyFeed _feed = const BeautyFeed(0, []);
  bool _loading = false;
  bool _failed = false;
  bool _favoritesFailed = false;
  int _session = 0;
  String _lang = 'ru';

  bool _enabled = true;

  /// Opens a salon from a visit; the module provides it.
  Widget Function(String salonId)? salonPage;

  /// The server's switch for the direction; kept as last answered when it cannot be asked.
  bool get enabled => _enabled;

  Future<void> loadStatus() async {
    try {
      final on = await api.enabled();
      if (on == _enabled) return;
      _enabled = on;
      notifyListeners();
    } on BeautyException {
      // Unreachable: the screens themselves report it.
    }
  }

  List<ClientAppointment> get appointments => _appointments;
  bool get hasMore => _hasMore;
  bool get loadingMore => _loadingMore;
  BeautyFeed get feed => _feed;
  bool get loading => _loading;
  bool get failed => _failed;
  List<SalonCard>? get favoriteSalons => _favorites;
  bool get favoritesFailed => _favoritesFailed;
  bool isFavorite(String salonId) => _favorites?.any((f) => f.id == salonId) ?? false;

  static OrdersTab tabOf(String status) => switch (status) {
        'completed' => OrdersTab.completed,
        'cancelled' || 'declined' || 'no_show' => OrdersTab.cancelled,
        _ => OrdersTab.active,
      };

  Future<void> refresh(String lang, {required bool signedIn}) async {
    _lang = lang;
    await loadStatus();
    if (!signedIn) return;
    await Future.wait([loadAppointments(), loadFeed(), loadFavorites()]);
  }

  Future<void> loadAppointments() async {
    final session = _session;
    _loading = true;
    notifyListeners();
    try {
      // Every page the client has opened is read again, so a refresh does not shorten the list.
      final all = <String, ClientAppointment>{};
      var hasMore = false;
      for (var page = 0; page < _pages; page++) {
        final next = await api.appointments(_lang, page: page);
        if (session != _session) return;
        for (final a in next.items) {
          all[a.visit.id] = a;
        }
        hasMore = next.hasNext;
        if (!hasMore) break;
      }
      _appointments = all.values.toList();
      _hasMore = hasMore;
      _failed = false;
    } on BeautyException {
      if (session != _session) return;
      _failed = true;
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final session = _session;
    _loadingMore = true;
    notifyListeners();
    try {
      final next = await api.appointments(_lang, page: _pages);
      if (session != _session) return;
      final known = {for (final a in _appointments) a.visit.id};
      _appointments = [..._appointments, for (final a in next.items) if (!known.contains(a.visit.id)) a];
      _hasMore = next.hasNext;
      _pages++;
    } on BeautyException {
      // The button stays, so the client can try again.
    }
    if (session != _session) return;
    _loadingMore = false;
    notifyListeners();
  }

  Future<void> loadFeed() async {
    final session = _session;
    try {
      final feed = await api.notifications();
      if (session != _session) return;
      _feed = feed;
      notifyListeners();
    } on BeautyException {
      // Badge and list keep the last answer; the next refresh retries.
    }
  }

  Future<void> markNoticesRead() async {
    if (_feed.unread == 0) return;
    try {
      await api.markNotificationsRead();
      await loadFeed();
    } on BeautyException {
      // Stays unread; the next visit retries.
    }
  }

  Future<void> loadFavorites() async {
    final session = _session;
    try {
      final list = await api.favorites();
      if (session != _session) return;
      _favorites = list;
      _favoritesFailed = false;
    } on BeautyException {
      if (session != _session) return;
      _favoritesFailed = true;
    }
    notifyListeners();
  }

  /// Optimistic; the list is restored and false returned when the server refuses.
  Future<bool> setFavorite(SalonCard salon, bool favorite) async {
    final session = _session;
    final before = _favorites;
    final rest = [for (final f in _favorites ?? const <SalonCard>[]) if (f.id != salon.id) f];
    _favorites = favorite ? [salon, ...rest] : rest;
    notifyListeners();
    try {
      await api.setFavorite(salon.id, favorite);
      return true;
    } on BeautyException {
      if (session != _session) return false;
      _favorites = before;
      notifyListeners();
      return false;
    }
  }

  void signedOut() {
    _session++;
    _appointments = const [];
    _pages = 1;
    _hasMore = false;
    _loadingMore = false;
    _favorites = null;
    _feed = const BeautyFeed(0, []);
    _loading = false;
    _failed = false;
    notifyListeners();
  }
}
