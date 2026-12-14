import '../booking/models.dart' show ContractUnavailable;
import '../catalog/catalog_repository.dart' show CatalogServicePage;
import 'search_models.dart';

/// Server side of the full-screen search (ref 31): services with the catalog's server-side sorts, plus the
/// Masters and Companies tabs (API 1.30.0). Implemented by the HTTP backend.
abstract interface class SearchApi {
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating});
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20});
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20});

  /// Idempotent on the server (the favourite heart on a service card).
  Future<void> setFavorite(String serviceId, bool favorite);
}

/// Wired into the real app until a SearchApi exists: every call reports the missing contract honestly.
class NotConnectedSearchApi implements SearchApi {
  const NotConnectedSearchApi();
  static const _e = ContractUnavailable('no search API in this environment');

  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) async => throw _e;

  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async => throw _e;

  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async => throw _e;

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async => throw _e;
}
