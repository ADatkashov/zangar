import 'ops_http.dart';

const leadStages = ['NEW_LEAD', 'CONTACTED', 'INTERESTED', 'REGISTERED', 'ONBOARDING', 'ACTIVE', 'RETAINED', 'LOST'];
const leadTypes = ['company', 'service_organisation', 'beauty_salon', 'individual_specialist'];
const leadDirections = ['home-services', 'beauty'];
const leadSources = [
  'inbound_request', 'referral', 'partner_recommendation', 'website', 'event', 'field_visit', 'public_business_listing', 'other',
];
const leadLostReasons = ['not_interested', 'no_response', 'terms', 'competitor', 'not_eligible', 'duplicate', 'objected_to_contact', 'other'];
const contactChannels = ['phone', 'email', 'messenger', 'meeting', 'other'];
const contactOutcomes = ['no_answer', 'reached', 'interested', 'not_interested', 'follow_up'];

typedef LeadRow = ({
  String id,
  String type,
  String direction,
  String city,
  String source,
  String stage,
  String? organisation,
  String? contact,
  String? nextAction,
  String? nextActionDue,
  String? retentionUntil,
  bool erased,
});

typedef LeadPage = ({int total, List<LeadRow> items});

typedef LeadDetail = ({
  LeadRow lead,
  String? phone,
  String? email,
  String? consentNote,
  String? lostReason,
  List<({String? from, String to, String? lostReason, DateTime? at})> stages,
  List<({String channel, String outcome, DateTime? at})> contacts,
  ({String? stage, bool differs, String? unavailableReason})? suggestion,
});

typedef FunnelStage = ({String stage, int current, int reached, double? conversion});
typedef FunnelGroup = ({String key, int total, int lost});
typedef Funnel = ({int total, int lost, List<FunnelStage> stages, Map<String, int> lostByReason, List<FunnelGroup> bySource, List<FunnelGroup> byCity});

typedef RetentionPolicy = ({bool enabled, int days, String action, int dueNow, int removed});

LeadRow _row(Map<String, dynamic> r) => (
  id: r['id'] as String,
  type: r['type'] as String,
  direction: r['direction'] as String,
  city: r['city'] as String,
  source: r['source'] as String,
  stage: r['stage'] as String,
  organisation: r['organisationName'] as String?,
  contact: r['contactName'] as String?,
  nextAction: r['nextAction'] as String?,
  nextActionDue: r['nextActionDue'] as String?,
  retentionUntil: r['retentionUntil'] as String?,
  erased: (r['erased'] as bool?) ?? r['erasedAt'] != null,
);

LeadDetail _detail(Map<String, dynamic> d) {
  final l = d['lead'] as Map<String, dynamic>;
  final s = d['suggestion'] as Map<String, dynamic>?;
  return (
    lead: _row(l),
    phone: l['contactPhone'] as String?,
    email: l['contactEmail'] as String?,
    consentNote: l['consentNote'] as String?,
    lostReason: l['lostReason'] as String?,
    stages: [
      for (final h in opsRows(d['stageHistory']))
        (from: h['fromStage'] as String?, to: h['toStage'] as String, lostReason: h['lostReason'] as String?, at: opsTime(h['occurredAt'])),
    ],
    contacts: [
      for (final h in opsRows(d['contactHistory']))
        (channel: h['channel'] as String, outcome: h['outcome'] as String, at: opsTime(h['occurredAt'])),
    ],
    suggestion: s == null
        ? null
        : (stage: s['stage'] as String?, differs: (s['differsFromManual'] as bool?) ?? false, unavailableReason: s['unavailableReason'] as String?),
  );
}

List<FunnelGroup> _groups(Object? v) => [
  for (final g in opsRows(v)) (key: g['key'] as String, total: opsInt(g['total']), lost: opsInt(g['lost'])),
];

/// Partner acquisition leads (docs/marketing/PARTNER_ACQUISITION.md). Every call needs `PARTNER_LEADS`.
class PartnerLeadsApi {
  PartnerLeadsApi(this._http);
  final OpsHttp _http;

  Future<LeadPage> list({String stage = '', String direction = '', bool retentionDue = false, int offset = 0, int limit = 25}) async {
    final d = await _http.object('GET', '/partner-leads', query: {
      'stage': stage,
      'direction': direction,
      if (retentionDue) 'retentionDue': 'true',
      'offset': '$offset',
      'limit': '$limit',
    });
    return (total: opsInt(d['total']), items: [for (final r in opsRows(d['items'])) _row(r)]);
  }

  Future<RetentionPolicy> retention() async {
    final d = await _http.object('GET', '/partner-leads/retention');
    return (
      enabled: d['unprocessedEnabled'] as bool,
      days: opsInt(d['unprocessedDays']),
      action: d['unprocessedAction'] as String,
      dueNow: opsInt(d['dueNow']),
      removed: opsInt(d['anonymisedTotal']) + opsInt(d['deletedTotal']),
    );
  }

  Future<Funnel> funnel() async {
    final d = await _http.object('GET', '/partner-leads/funnel');
    return (
      total: opsInt(d['total']),
      lost: opsInt(d['lost']),
      stages: [
        for (final s in opsRows(d['stages']))
          (stage: s['stage'] as String, current: opsInt(s['current']), reached: opsInt(s['reached']), conversion: (s['conversionFromPrevious'] as num?)?.toDouble()),
      ],
      lostByReason: ((d['lostByReason'] as Map<String, dynamic>?) ?? const {}).map((k, v) => MapEntry(k, opsInt(v))),
      bySource: _groups(d['bySource']),
      byCity: _groups(d['byCity']),
    );
  }

  Future<LeadDetail> detail(String id) async => _detail(await _http.object('GET', '/partner-leads/$id'));
  Future<void> create(Map<String, Object> fields) => _http.call('POST', '/partner-leads', body: fields);
  Future<void> move(String id, String stage, [String? lostReason]) =>
      _http.call('POST', '/partner-leads/$id/stage', body: {'stage': stage, 'lostReason': ?lostReason});
  Future<void> logContact(String id, String channel, String outcome) =>
      _http.call('POST', '/partner-leads/$id/contacts', body: {'channel': channel, 'outcome': outcome});
  Future<void> erase(String id) => _http.call('POST', '/partner-leads/$id/erase');
}
