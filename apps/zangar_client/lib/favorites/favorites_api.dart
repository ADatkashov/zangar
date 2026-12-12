import '../booking/models.dart' show ContractUnavailable;
import '../catalog/catalog_repository.dart' show CatalogService;

/// Server side of the dedicated Favorites screen (Home Services `GET /api/v1/me/favorites`, API 1.28.0).
/// Implemented by the HTTP backend; failures are `BookingApiException`s.
abstract interface class FavoritesApi {
  /// The signed-in user's favourite services, newest favourite first, localized by [lang].
  Future<List<CatalogService>> listFavorites(String lang);

  /// Idempotent on the server: removing a non-favourite is not an error.
  Future<void> setFavorite(String serviceId, bool favorite);
}

/// Wired into the real app until a FavoritesApi exists: every call reports the missing contract honestly.
class NotConnectedFavoritesApi implements FavoritesApi {
  const NotConnectedFavoritesApi();
  static const _e = ContractUnavailable('no favorites API in this environment');

  @override
  Future<List<CatalogService>> listFavorites(String lang) async => throw _e;

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async => throw _e;
}
