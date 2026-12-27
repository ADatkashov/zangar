import '../booking/booking_transport.dart';
import '../catalog/catalog_repository.dart' show CatalogServicePage;
import 'search_models.dart';

class CatalogSearchQueries {
  const CatalogSearchQueries(this.transport);

  final BookingTransport transport;

  Future<Map<String, dynamic>> _page(String resource, Map<String, String> params) async {
    final uri = transport.uri('/api/v1/me/catalog/$resource', params);
    return await transport.json(() => transport.get(uri)) as Map<String, dynamic>;
  }

  Future<CatalogServicePage> searchServices({
    required String lang,
    String? city,
    required String query,
    required String sort,
    required int page,
    int size = 20,
    int? minPrice,
    int? maxPrice,
    double? minRating,
  }) async {
    final pageData = await _page('services', {
      'lang': lang,
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'sort': sort,
      if (minPrice != null) 'minPrice': '$minPrice',
      if (maxPrice != null) 'maxPrice': '$maxPrice',
      if (minRating != null) 'minRating': '$minRating',
      'page': '$page',
      'size': '$size',
    });
    return CatalogServicePage.fromJson(pageData);
  }

  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async {
    final pageData = await _page('masters', {'lang': lang, 'city': ?city, if (query.isNotEmpty) 'query': query, 'page': '$page', 'size': '$size'});
    return MasterPage.fromJson(pageData);
  }

  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async {
    final pageData = await _page('companies', {'city': ?city, if (query.isNotEmpty) 'query': query, 'page': '$page', 'size': '$size'});
    return CompanyPage.fromJson(pageData);
  }
}
