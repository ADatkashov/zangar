import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import 'home_api.dart';
import 'home_models.dart';

/// Home over the Home Services API: the screen, the "All" lists, master profiles and view history.
class HttpHomeApi implements HomeBrowseApi {
  const HttpHomeApi(this.transport);

  final BookingTransport transport;

  Future<Map<String, dynamic>> _read(String path, Map<String, String> query, [List<String> recent = const []]) async {
    var uri = transport.uri(path, query);
    if (recent.isNotEmpty) uri = uri.replace(queryParameters: {...uri.queryParameters, 'recent': recent});
    return await transport.json(() => transport.get(uri)) as Map<String, dynamic>;
  }

  Future<void> _write(String method, String path) async {
    await transport.json(() => http.Request(method, transport.uri(path))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<HomeData> home(String lang) => homeInCity(lang, null);

  @override
  Future<HomeData> homeInCity(String lang, String? city) => homeWithRecent(lang, city, const []);

  @override
  Future<HomeData> homeWithRecent(String lang, String? city, List<String> recent) async =>
      HomeData.fromJson(await _read('/api/v1/me/home', {'lang': lang, 'city': ?city}, recent));

  @override
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []}) async =>
      HomeSectionPage.fromJson(await _read('/api/v1/me/home/sections/$key', {'lang': lang, 'city': ?city, 'page': '$page'}, recent));

  @override
  Future<HomeMasterProfile> master(String id, {required String lang, String? city}) async =>
      HomeMasterProfile.fromJson(await _read('/api/v1/me/catalog/masters/$id', {'lang': lang, 'city': ?city}));

  @override
  Future<void> setMasterFavorite(String masterId, bool favorite) => _write(favorite ? 'PUT' : 'DELETE', '/api/v1/me/catalog/masters/$masterId/favorite');

  @override
  Future<void> recordView(String serviceId) => _write('POST', '/api/v1/me/catalog/services/$serviceId/view');
}

/// Lets the HTTP backend expose [HomeBrowseApi] by forwarding to [HttpHomeApi].
mixin HomeDelegate implements HomeBrowseApi {
  HttpHomeApi get homeHttp;

  @override
  Future<HomeData> home(String lang) => homeHttp.home(lang);

  @override
  Future<HomeData> homeInCity(String lang, String? city) => homeHttp.homeInCity(lang, city);

  @override
  Future<HomeData> homeWithRecent(String lang, String? city, List<String> recent) => homeHttp.homeWithRecent(lang, city, recent);

  @override
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []}) =>
      homeHttp.section(key, lang: lang, city: city, page: page, recent: recent);

  @override
  Future<HomeMasterProfile> master(String id, {required String lang, String? city}) => homeHttp.master(id, lang: lang, city: city);

  @override
  Future<void> setMasterFavorite(String masterId, bool favorite) => homeHttp.setMasterFavorite(masterId, favorite);

  @override
  Future<void> recordView(String serviceId) => homeHttp.recordView(serviceId);
}
