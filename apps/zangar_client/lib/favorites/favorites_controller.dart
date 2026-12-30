import 'package:flutter/foundation.dart';

import '../catalog/catalog_repository.dart' show CatalogService;
import 'favorites_api.dart';

/// The state of the Favorites screen: the server's list, loaded per language, with optimistic removal
/// (the heart tap hides the card at once and a failed request puts it back where it was).
class FavoritesController extends ChangeNotifier {
  FavoritesController(this._api);

  final FavoritesApi _api;

  List<CatalogService> items = const [];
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
      final list = await _api.listFavorites(lang);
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
  Future<void> remove(String serviceId) async {
    if (!_inFlight.add(serviceId)) return;
    final index = items.indexWhere((s) => s.id == serviceId);
    if (index < 0) {
      _inFlight.remove(serviceId);
      return;
    }
    final removed = items[index];
    items = [...items]..removeAt(index);
    removeFailed = false;
    _touch();
    try {
      await _api.setFavorite(serviceId, false);
    } on Object {
      if (!_disposed) {
        items = [...items]..insert(index.clamp(0, items.length), removed);
        removeFailed = true;
      }
    } finally {
      _inFlight.remove(serviceId);
      _touch();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
