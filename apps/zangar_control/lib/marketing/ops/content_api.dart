import 'ops_http.dart';

/// Server enumerations and limits of the content library.
const contentTypes = ['social_post', 'landing_page', 'email_copy', 'push_copy', 'ad_text', 'seo_aso'];
const contentStatuses = ['draft', 'review_required', 'approved', 'scheduled', 'rejected', 'archived'];
const contentLanguages = ['ru', 'kk', 'en'];
const maxContentName = 120;
const maxContentTitle = 200;
const maxContentKeywords = 500;
const contentBodyLimits = {'social_post': 2200, 'landing_page': 8000, 'email_copy': 8000, 'push_copy': 240, 'ad_text': 300, 'seo_aso': 4000};

typedef ContentVariant = ({String title, String body, String? keywords});

/// Variants by language; a language that is not written is absent.
typedef ContentVariants = Map<String, ContentVariant>;

typedef ContentItem = ({
  String id,
  String type,
  String status,
  int version,
  String name,
  ContentVariants variants,
  List<String> cities,
  List<String> services,
  String? campaignId,
  String? scheduledOn,
  String? sourceTaskId,
  String createdBy,
  DateTime? createdAt,
  DateTime? updatedAt,
  String? submittedBy,
  String? decidedBy,
  DateTime? decidedAt,
  String? decisionNote,
});

typedef ContentVersion = ({int version, String name, ContentVariants variants, String author, DateTime? createdAt});
typedef ContentEvent = ({String action, String? fromStatus, String toStatus, int version, String? note, String actor, DateTime? at});

/// What an operator writes; the type is fixed once the item exists.
typedef ContentDraft = ({String name, ContentVariants variants, List<String> cities, List<String> services, String? campaignId});

typedef ContentFilter = ({String type, String status, String city, String service, String campaignId, String from, String to});

const noContentFilter = (type: '', status: '', city: '', service: '', campaignId: '', from: '', to: '');

ContentVariants _variants(Object? v) => {
  for (final lang in contentLanguages)
    if ((v as Map<String, dynamic>?)?[lang] case final Map<String, dynamic> d)
      lang: (title: d['title'] as String, body: d['body'] as String, keywords: d['keywords'] as String?),
};

List<String> _strings(Object? v) => ((v ?? const <dynamic>[]) as List<dynamic>).cast<String>();

ContentItem contentItemOf(Map<String, dynamic> d) => (
  id: d['id'] as String,
  type: d['type'] as String,
  status: d['status'] as String,
  version: opsInt(d['version']),
  name: d['name'] as String,
  variants: _variants(d['variants']),
  cities: _strings(d['cities']),
  services: _strings(d['services']),
  campaignId: d['campaignId'] as String?,
  scheduledOn: d['scheduledOn'] as String?,
  sourceTaskId: d['sourceTaskId'] as String?,
  createdBy: d['createdBy'] as String,
  createdAt: opsTime(d['createdAt']),
  updatedAt: opsTime(d['updatedAt']),
  submittedBy: d['submittedBy'] as String?,
  decidedBy: d['decidedBy'] as String?,
  decidedAt: opsTime(d['decidedAt']),
  decisionNote: d['decisionNote'] as String?,
);

Map<String, Object?> contentDraftBody(ContentDraft d) => {
  'name': d.name,
  'variants': {
    for (final e in d.variants.entries) e.key: {'title': e.value.title, 'body': e.value.body, 'keywords': ?e.value.keywords},
  },
  'cities': d.cities,
  'services': d.services,
  'campaignId': ?d.campaignId,
};

/// `/content`: the internal library. No call publishes or sends anything.
class ContentApi {
  ContentApi(this._http);
  final OpsHttp _http;

  static String _item(String id) => '/content/${Uri.encodeComponent(id)}';

  Future<({int total, List<ContentItem> items})> page(ContentFilter f, {required int offset, required int limit}) async {
    final d = await _http.object('GET', '/content', query: {
      'type': f.type,
      'status': f.status,
      'city': f.city,
      'service': f.service,
      'campaignId': f.campaignId,
      'scheduledFrom': f.from,
      'scheduledTo': f.to,
      'offset': '$offset',
      'limit': '$limit',
    });
    return (total: opsInt(d['total']), items: [for (final x in opsRows(d['items'])) contentItemOf(x)]);
  }

  Future<ContentItem> get(String id) async => contentItemOf(await _http.object('GET', _item(id)));

  Future<ContentItem> create(String type, ContentDraft d) async =>
      contentItemOf(await _http.object('POST', '/content', body: {'type': type, ...contentDraftBody(d)}));

  Future<ContentItem> edit(String id, int expectedVersion, ContentDraft d) async =>
      contentItemOf(await _http.object('PUT', _item(id), body: {'expectedVersion': expectedVersion, ...contentDraftBody(d)}));

  Future<void> submit(String id, int version) => _http.call('POST', '${_item(id)}/submit', body: {'version': version});

  Future<void> decide(String id, int version, {required bool approve, String note = ''}) => _http.call(
    'POST',
    '${_item(id)}/${approve ? 'approve' : 'reject'}',
    body: {'version': version, if (note.isNotEmpty) 'note': note},
  );

  Future<void> schedule(String id, int version, String date) =>
      _http.call('POST', '${_item(id)}/schedule', body: {'version': version, 'date': date});

  Future<void> unschedule(String id) => _http.call('POST', '${_item(id)}/unschedule');

  Future<void> archive(String id) => _http.call('POST', '${_item(id)}/archive');

  Future<({int total, List<ContentVersion> items})> versions(String id, {int offset = 0, int limit = 100}) async {
    final d = await _http.object('GET', '${_item(id)}/versions', query: {'offset': '$offset', 'limit': '$limit'});
    return (
      total: opsInt(d['total']),
      items: [
        for (final v in opsRows(d['items']))
          (
            version: opsInt(v['version']),
            name: v['name'] as String,
            variants: _variants(v['variants']),
            author: v['author'] as String,
            createdAt: opsTime(v['createdAt']),
          ),
      ],
    );
  }

  Future<({int total, List<ContentEvent> items})> history(String id, {int offset = 0, int limit = 25}) async {
    final d = await _http.object('GET', '${_item(id)}/history', query: {'offset': '$offset', 'limit': '$limit'});
    return (
      total: opsInt(d['total']),
      items: [
        for (final e in opsRows(d['items']))
          (
            action: e['action'] as String,
            fromStatus: e['fromStatus'] as String?,
            toStatus: e['toStatus'] as String,
            version: opsInt(e['version']),
            note: e['note'] as String?,
            actor: e['actor'] as String,
            at: opsTime(e['occurredAt']),
          ),
      ],
    );
  }
}
