import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../search/search_models.dart' show CatalogMaster;

/// The HTTP side of the favourites: Home Services `/api/v1/me/favorites` and `/api/v1/me/favorite-masters`.
class HttpFavoritesApi {
  HttpFavoritesApi(this._transport);
  final BookingTransport _transport;

  Future<List<dynamic>> _list(String path, Map<String, String> query) async =>
      await _transport.json(() => _transport.get(_transport.uri(path, query))) as List<dynamic>;

  Future<List<CatalogService>> listFavorites(String lang) async =>
      [for (final j in (await _list('/api/v1/me/favorites', {'lang': lang})).cast<Map<String, dynamic>>()) CatalogService.fromJson(j)];

  Future<List<CatalogMaster>> listFavoriteMasters(String lang, {String? city}) async =>
      [for (final j in (await _list('/api/v1/me/favorite-masters', {'lang': lang, 'city': ?city})).cast<Map<String, dynamic>>()) CatalogMaster.fromJson(j)];

  Future<void> setFavorite(String serviceId, bool favorite) async {
    await _transport.json(
        () => http.Request(favorite ? 'PUT' : 'DELETE', _transport.uri('/api/v1/me/favorites/$serviceId'))..headers['Accept'] = 'application/json',
        ok: const {200, 204});
  }
}
