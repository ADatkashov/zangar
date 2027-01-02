import 'ops_http.dart';

const storeTargets = ['app_store', 'google_play', 'landing_page'];

/// Content types each destination accepts.
List<String> storeTypes(String target) => target == 'landing_page' ? const ['seo_aso', 'landing_page'] : const ['seo_aso'];

typedef StoreProblem = ({String locale, String field, String code, int? limit, int? length, String? match});
typedef StoreFields = ({String title, String summary, String description, String? keywords});
typedef StoreExported = ({String id, String name, int version, List<String> cities, List<String> services, Map<String, StoreFields> texts});
typedef StoreSkipped = ({String id, String name, List<StoreProblem> problems});
typedef StoreExport = ({bool? verticalEnabled, List<StoreExported> items, List<StoreSkipped> skipped});

List<StoreProblem> _problems(Object? v) => [
  for (final p in opsRows(v))
    (
      locale: p['locale'] as String,
      field: p['field'] as String,
      code: p['code'] as String,
      limit: opsIntOrNull(p['limit']),
      length: opsIntOrNull(p['length']),
      match: p['match'] as String?,
    ),
];

StoreFields _fields(Map<String, dynamic> f) =>
    (title: f['title'] as String, summary: f['summary'] as String, description: f['description'] as String, keywords: f['keywords'] as String?);

/// Validation and export of approved store and landing texts. Both are reads: nothing is published anywhere.
class StoreApi {
  StoreApi(this._http);
  final OpsHttp _http;

  /// Problems of one library item for [target]; empty when it is ready.
  Future<List<StoreProblem>> check(String id, String target) async {
    final d = await _http.object('GET', '/content/${Uri.encodeComponent(id)}/check', query: {'target': target});
    return _problems(d['problems']);
  }

  Future<StoreExport> export(String target, {String city = '', String vertical = ''}) async {
    final d = await _http.object('GET', '/content/export', query: {'target': target, 'city': city, 'vertical': vertical});
    return (
      verticalEnabled: d['verticalEnabled'] as bool?,
      items: [
        for (final i in opsRows(d['items']))
          (
            id: i['id'] as String,
            name: i['name'] as String,
            version: opsInt(i['version']),
            cities: ((i['cities'] as List<dynamic>?) ?? const []).cast<String>(),
            services: ((i['services'] as List<dynamic>?) ?? const []).cast<String>(),
            texts: {
              for (final e in (i['texts'] as Map<String, dynamic>).entries)
                if (e.value case final Map<String, dynamic> f) e.key: _fields(f),
            },
          ),
      ],
      skipped: [for (final s in opsRows(d['skipped'])) (id: s['id'] as String, name: s['name'] as String, problems: _problems(s['problems']))],
    );
  }
}
