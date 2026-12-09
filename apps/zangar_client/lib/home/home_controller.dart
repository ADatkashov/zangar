import 'package:flutter/foundation.dart';

import '../booking/models.dart';
import 'home_api.dart';
import 'home_models.dart';

/// State of the Home screen. All data comes from the server; nothing is persisted on the phone (favourites live in PostgreSQL, so they
/// survive a restart and follow the account). A favourite tap is shown at once and rolled back when the server refuses it.
class HomeController extends ChangeNotifier {
  HomeController(this._api);

  final HomeApi _api;
  HomeData? _data;
  bool _loading = false;
  Object? _error;
  String? _lang;
  bool _favoriteFailed = false;
  int _generation = 0;

  HomeData? get data => _data;
  bool get loading => _loading;

  /// The last load failed. Data from an earlier successful load stays visible (stale but real) next to the error.
  Object? get error => _error;
  bool get favoriteFailed => _favoriteFailed;
  void ackFavoriteFailure() => _favoriteFailed = false;

  /// Loads (or reloads) in [lang]. A newer call wins over an older one still in flight.
  Future<void> load(String lang) async {
    final mine = ++_generation;
    _lang = lang;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final d = await _api.home(lang);
      if (mine != _generation) return;
      _data = d;
    } on Object catch (e) {
      if (mine != _generation) return;
      _error = e;
    } finally {
      if (mine == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// One catalog service, for opening it from a card or a banner.
  Future<ServiceOffer> service(String id) => _api.service(id);

  Future<void> refresh() => load(_lang ?? 'ru');

  Future<void> toggleFavorite(String serviceId) async {
    final d = _data;
    if (d == null) return;
    final current = d.popular.where((p) => p.id == serviceId).firstOrNull;
    if (current == null) return;
    final wanted = !current.favorite;
    _set(serviceId, wanted);
    try {
      await _api.setFavorite(serviceId, wanted);
    } on Object {
      _set(serviceId, !wanted);
      _favoriteFailed = true;
      notifyListeners();
    }
  }

  void _set(String id, bool favorite) {
    final d = _data;
    if (d == null) return;
    _data = d.copyWith(popular: [for (final p in d.popular) p.id == id ? p.withFavorite(favorite) : p]);
    notifyListeners();
  }

  void clear() {
    _generation++;
    _data = null;
    _error = null;
    _loading = false;
    notifyListeners();
  }
}
