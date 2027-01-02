import 'package:flutter/foundation.dart';

import '../catalog/catalog_repository.dart' show CatalogService;
import '../search/search_models.dart' show CatalogMaster;
import 'favorites_api.dart';

/// One tab of the Favorites screen: the server's list, loaded per language, with optimistic removal
/// (the tap hides the row at once and a failed request puts it back where it was).
class FavoriteList<T> extends ChangeNotifier {
  FavoriteList({required this._fetch, required this._unmark, required this._idOf});

  final Future<List<T>> Function(String lang) _fetch;
  final Future<void> Function(String id) _unmark;
  final String Function(T item) _idOf;

  List<T> items = const [];
  bool loading = true;
  bool failed = false;

  /// Why the last load failed.
  Object? error;
  bool removeFailed = false;
  bool _disposed = false;
  int _seq = 0;
  final Set<String> _inFlight = {};

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  void ackRemoveFailure() {
    removeFailed = false;
  }

  Future<void> load(String lang, {bool silent = false}) async {
    final seq = ++_seq;
    if (!silent) {
      loading = items.isEmpty;
      failed = false;
      _touch();
    }
    try {
      final list = await _fetch(lang);
      if (_disposed || seq != _seq) return;
      items = list;
      failed = false;
    } on Object catch (e) {
      if (_disposed || seq != _seq) return;
      error = e;
      if (items.isEmpty) failed = true; // a silent refresh keeps the last good list
    }
    loading = false;
    _touch();
  }

  /// Removes one favourite optimistically; a server refusal restores the card at its old position.
  /// A second tap while the request is in flight is ignored.
  Future<void> remove(String id) async {
    if (!_inFlight.add(id)) return;
    final index = items.indexWhere((item) => _idOf(item) == id);
    if (index < 0) {
      _inFlight.remove(id);
      return;
    }
    final removed = items[index];
    items = [...items]..removeAt(index);
    removeFailed = false;
    _touch();
    try {
      await _unmark(id);
    } on Object {
      if (!_disposed) {
        items = [...items]..insert(index.clamp(0, items.length), removed);
        removeFailed = true;
      }
    } finally {
      _inFlight.remove(id);
      _touch();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class FavoritesController extends FavoriteList<CatalogService> {
  FavoritesController(FavoritesApi api) : super(fetch: api.listFavorites, unmark: (id) => api.setFavorite(id, false), idOf: (s) => s.id);
}

class FavoriteMastersController extends FavoriteList<CatalogMaster> {
  FavoriteMastersController(FavoritesApi api, {String? city})
      : super(fetch: (lang) => api.listFavoriteMasters(lang, city: city), unmark: (id) => api.setMasterFavorite(id, false), idOf: (m) => m.id);
}
