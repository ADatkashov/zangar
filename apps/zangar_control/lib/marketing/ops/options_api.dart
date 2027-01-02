import '../../config.dart';
import '../../disputes/models.dart' show ControlApiException;
import 'ops_http.dart';

/// A choice of a picker: the server code and its name in the operator's language.
typedef Option = ({String code, String name});

/// Choices for pickers, read from the platform catalogs so that nobody types identifiers by hand.
class OptionsApi {
  OptionsApi(this._http);
  final OpsHttp _http;

  Future<List<Option>> cities(String lang) async => [
    for (final c in opsRows(await _http.root('GET', '/api/v1/me/geo/cities', query: {'lang': lang}))) (code: c['slug'] as String, name: c['name'] as String),
  ];

  /// Verticals with their stored codes (`home_services`, `beauty`). The settings list includes switched-off ones; a role
  /// without it (no `ORDERS_READ`) gets the public list, which has only those offered in [city].
  Future<List<Option>> verticals(String lang) async {
    try {
      final d = await _http.root('GET', '/api/v1/control/verticals') as Map<String, dynamic>;
      return [
        for (final v in opsRows(d['items']))
          (code: v['code'] as String, name: (v['title${lang == 'kk' ? 'Kk' : (lang == 'en' ? 'En' : 'Ru')}'] as String?) ?? v['code'] as String),
      ];
    } on ControlApiException catch (e) {
      if (!e.forbidden) rethrow;
    }
    final d = await _http.root('GET', '/api/v1/verticals', query: {'city': AppConfig.defaultCity, 'lang': lang}) as Map<String, dynamic>;
    return [for (final v in opsRows(d['items'])) (code: v['code'] as String, name: v['title'] as String)];
  }

  Future<List<Option>> categories(String lang) async => [
    for (final c in opsRows(await _http.root('GET', '/api/v1/categories')))
      (code: c['id'] as String, name: (c[lang == 'kk' ? 'titleKk' : (lang == 'en' ? 'titleEn' : 'titleRu')] as String?) ?? c['id'] as String),
  ];

  /// Catalog services offered in [city].
  Future<List<Option>> services(String city) async => [
    for (final s in opsRows(await _http.root('GET', '/api/v1/services', query: {'city': city}))) (code: s['id'] as String, name: s['title'] as String),
  ];
}
