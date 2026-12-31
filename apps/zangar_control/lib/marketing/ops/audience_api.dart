import 'ops_http.dart';
import 'rule_fields.dart';

export 'rule_fields.dart';

/// One marketing audience (CLIENT, PRO, BUSINESS). A `null` count is a small group the server withheld.
typedef AudienceCount = ({String audience, int? people, int? consented, int? withDevice, int minCohort});

/// A stored segment and whom it addresses.
typedef AudienceSegment = ({String id, String name, String audience});

/// Size and push-reachable size of one segment; `null` when withheld.
typedef SegmentSize = ({int? size, int? reachable, int minCohort});

/// `GET /audiences` and the segments: counts only, never people.
class AudienceApi {
  AudienceApi(this._http);
  final OpsHttp _http;

  Future<List<AudienceCount>> audiences() async => [
    for (final a in await _http.list('/audiences'))
      (
        audience: a['audience'] as String,
        people: opsIntOrNull(a['people']),
        consented: opsIntOrNull(a['consented']),
        withDevice: opsIntOrNull(a['withDevice']),
        minCohort: opsInt(a['minCohort']),
      ),
  ];

  Future<List<AudienceSegment>> segments() async => [
    for (final s in await _http.list('/segments'))
      if (s['active'] == true) (id: s['id'] as String, name: s['name'] as String, audience: (s['audience'] as String?) ?? 'CLIENT'),
  ];

  Future<SegmentSize> estimate(String id) async =>
      _size(await _http.object('GET', '/segments/$id/estimate'));

  static SegmentSize _size(Map<String, dynamic> d) => (
    size: opsIntOrNull(d['size']),
    reachable: opsIntOrNull(d['pushReachable']),
    minCohort: opsInt(d['minCohort']),
  );

  /// The size of an unsaved rule. Needs `MARKETING_WRITE`; nothing is stored.
  Future<SegmentSize> preview(
    String audience,
    List<RuleCondition> rule,
  ) async => _size(
    await _http.object(
      'POST',
      '/segments/preview',
      body: {'audience': audience, 'rule': ruleBody(rule)},
    ),
  );

  Future<void> create(String name, String audience, List<RuleCondition> rule) =>
      _http.call(
        'POST',
        '/segments',
        body: {'name': name, 'audience': audience, 'rule': ruleBody(rule)},
      );

  Future<void> deactivate(String id) =>
      _http.call('POST', '/segments/${Uri.encodeComponent(id)}/deactivate');
}
