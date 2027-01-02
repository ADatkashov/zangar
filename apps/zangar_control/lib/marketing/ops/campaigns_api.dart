import 'ops_http.dart';

const campaignObjectives = ['acquisition', 'activation', 'retention', 'winback', 'awareness', 'slot_fill'];
const campaignChannels = ['in_app_banner', 'push', 'sms', 'email', 'referral', 'google_ads', 'meta_ads', 'tiktok_ads', 'influencer', 'offline_qr', 'organic'];
const campaignRecipients = ['CLIENT', 'PRO', 'BUSINESS'];
const maxCampaignName = 120;
const pushTitleMax = 65;
const pushBodyMax = 240;

typedef Campaign = ({
  String id,
  String name,
  String objective,
  String channel,
  String status,
  String approvalStatus,
  List<String> services,
  List<String> cities,
  Map<String, dynamic> audience,
  Map<String, dynamic> creative,
  String? landingDeepLink,
  String? startsAt,
  String? endsAt,
  int budgetTotalTenge,
  int budgetDailyTenge,
  String? fundingSource,
  String? partnerId,
  String? failureReason,
  String createdBy,
});

typedef CampaignEvent = ({String action, String? fromStatus, String toStatus, String? note, String actor, DateTime? at});

Campaign _campaign(Map<String, dynamic> r) => (
  id: r['id'] as String,
  name: r['name'] as String,
  objective: r['objective'] as String,
  channel: r['channel'] as String,
  status: r['status'] as String,
  approvalStatus: r['approvalStatus'] as String,
  services: ((r['services'] as List<dynamic>?) ?? const []).cast<String>(),
  cities: ((r['cities'] as List<dynamic>?) ?? const []).cast<String>(),
  audience: (r['audience'] as Map<String, dynamic>?) ?? const {},
  creative: (r['creative'] as Map<String, dynamic>?) ?? const {},
  landingDeepLink: r['landingDeepLink'] as String?,
  startsAt: r['startsAt'] as String?,
  endsAt: r['endsAt'] as String?,
  budgetTotalTenge: opsInt(r['budgetTotalTenge']),
  budgetDailyTenge: opsInt(r['budgetDailyTenge']),
  fundingSource: r['fundingSource'] as String?,
  partnerId: r['partnerId'] as String?,
  failureReason: r['failureReason'] as String?,
  createdBy: (r['createdBy'] as String?) ?? '',
);

/// `/campaigns`: creation, approval and lifecycle. Every rule is the server's.
class CampaignsApi {
  CampaignsApi(this._http);
  final OpsHttp _http;

  static String _one(String id) => '/campaigns/${Uri.encodeComponent(id)}';

  Future<List<Campaign>> list() async => [for (final r in await _http.list('/campaigns')) _campaign(r)];

  Future<Campaign> get(String id) async => _campaign(await _http.object('GET', _one(id)));

  Future<List<CampaignEvent>> history(String id) async => [
    for (final e in await _http.list('${_one(id)}/history'))
      (
        action: e['action'] as String,
        fromStatus: e['fromStatus'] as String?,
        toStatus: e['toStatus'] as String,
        note: e['note'] as String?,
        actor: e['actor'] as String,
        at: opsTime(e['at']),
      ),
  ];

  Future<void> create(Map<String, Object?> body) => _http.call('POST', '/campaigns', body: body);

  /// Only a draft can be updated; saving resets its approval.
  Future<void> update(String id, Map<String, Object?> body) => _http.call('PUT', _one(id), body: body);

  Future<void> submit(String id) => _http.call('POST', '${_one(id)}/submit');

  Future<void> decide(String id, {required bool approve, String note = ''}) =>
      _http.call('POST', '${_one(id)}/${approve ? 'approve' : 'reject'}', body: {if (note.isNotEmpty) 'note': note});

  Future<void> duplicate(String id) => _http.call('POST', '${_one(id)}/duplicate');

  /// `schedule | launch | pause | resume | complete | cancel | archive`.
  Future<void> act(String id, String action) => _http.call('POST', '${_one(id)}/actions/$action');
}
