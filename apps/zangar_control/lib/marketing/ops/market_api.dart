import 'ops_http.dart';

const observationKinds = ['confirmed_fact', 'assumption', 'recommendation'];
const observationCategories = ['feature', 'tariff', 'strategy', 'public_offer', 'market_fact', 'opportunity', 'recommendation'];

typedef Competitor = ({String id, String name, String? direction, String? website, String? note, bool active});

typedef Observation = ({
  String id,
  String? competitorName,
  String category,
  String kind,
  String origin,
  String? city,
  String title,
  String body,
  String? sourceUrl,
  String? retrievedOn,
  bool archived,
});

typedef ObservationPage = ({int total, List<Observation> items});

/// Competitors and market observations (docs/marketing/PARTNER_ACQUISITION.md, market intelligence).
class MarketApi {
  MarketApi(this._http);
  final OpsHttp _http;

  Future<List<Competitor>> competitors() async => [
    for (final r in await _http.list('/market/competitors'))
      (
        id: r['id'] as String,
        name: r['name'] as String,
        direction: r['direction'] as String?,
        website: r['websiteUrl'] as String?,
        note: r['note'] as String?,
        active: (r['active'] as bool?) ?? true,
      ),
  ];

  Future<void> createCompetitor(Map<String, Object> fields) => _http.call('POST', '/market/competitors', body: fields);

  Future<ObservationPage> observations({String kind = '', String category = '', int offset = 0, int limit = 25}) async {
    final d = await _http.object('GET', '/market/observations', query: {'kind': kind, 'category': category, 'offset': '$offset', 'limit': '$limit'});
    return (
      total: opsInt(d['total']),
      items: [
        for (final r in opsRows(d['items']))
          (
            id: r['id'] as String,
            competitorName: r['competitorName'] as String?,
            category: r['category'] as String,
            kind: r['kind'] as String,
            origin: (r['origin'] as String?) ?? 'manual',
            city: r['city'] as String?,
            title: r['title'] as String,
            body: r['body'] as String,
            sourceUrl: r['sourceUrl'] as String?,
            retrievedOn: r['retrievedOn'] as String?,
            archived: (r['archived'] as bool?) ?? false,
          ),
      ],
    );
  }

  Future<void> createObservation(Map<String, Object> fields) => _http.call('POST', '/market/observations', body: fields);
  Future<void> archive(String id) => _http.call('POST', '/market/observations/$id/archive');
}
