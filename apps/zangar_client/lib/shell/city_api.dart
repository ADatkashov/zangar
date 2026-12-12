import '../booking/models.dart';

/// A pickable city from `GET /me/geo/cities`: server slug + server-localized name.
class CityOption {
  const CityOption({required this.slug, required this.name});

  final String slug;
  final String name;

  factory CityOption.fromJson(Map<String, dynamic> j) => CityOption(slug: j['slug'] as String, name: j['name'] as String);
}

/// The city list and the user's selected city. Implemented by the real backend
/// adapter; tests use fakes. Selection is a server-side profile write.
abstract interface class CitiesApi {
  Future<List<CityOption>> cities(String lang);
  Future<void> setCity(String slug);
}

/// Honest fallback when no cities API is wired: every call reports the missing contract.
class NotConnectedCitiesApi implements CitiesApi {
  const NotConnectedCitiesApi();

  static const _e = ContractUnavailable('no cities API in this environment');

  @override
  Future<List<CityOption>> cities(String lang) async => throw _e;

  @override
  Future<void> setCity(String slug) async => throw _e;
}
