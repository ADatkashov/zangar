import 'ops_http.dart';

const linkTargets = ['home', 'category', 'service', 'promo', 'partner_signup'];
const refTargets = {'category', 'service', 'promo'};

typedef DeepLink = ({
  String code,
  String target,
  String? targetRef,
  String vertical,
  String? city,
  String? campaignId,
  String utmSource,
  String utmMedium,
  bool active,
  DateTime? expiresAt,
  String path,
  String? url,
  int opens,
  int installs,
});

/// [domainConfigured] is false while no link domain is set (no full URL exists); [enabled] is the feature flag.
typedef LinkList = ({bool domainConfigured, bool enabled, List<DeepLink> items});

typedef LinkDraft = ({
  String code,
  String target,
  String? targetRef,
  String vertical,
  String? city,
  String? campaignId,
  String utmSource,
  String utmMedium,
  String? utmCampaign,
  String? utmContent,
  String? expiresAt,
});

/// `/deep-links`: the registry and its anonymous open and install totals.
class LinksApi {
  LinksApi(this._http);
  final OpsHttp _http;

  Future<LinkList> list() async {
    final d = await _http.object('GET', '/deep-links');
    return (
      domainConfigured: d['domainConfigured'] as bool,
      enabled: d['enabled'] as bool,
      items: [for (final v in opsRows(d['items'])) _link(v['link'] as Map<String, dynamic>, v)],
    );
  }

  static DeepLink _link(Map<String, dynamic> l, Map<String, dynamic> v) {
    final utm = l['utm'] as Map<String, dynamic>;
    final counts = v['counts'] as Map<String, dynamic>;
    return (
      code: l['code'] as String,
      target: l['target'] as String,
      targetRef: l['targetRef'] as String?,
      vertical: l['vertical'] as String,
      city: l['city'] as String?,
      campaignId: l['campaignId'] as String?,
      utmSource: utm['source'] as String,
      utmMedium: utm['medium'] as String,
      active: l['active'] as bool,
      expiresAt: opsTime(l['expiresAt']),
      path: v['path'] as String,
      url: v['url'] as String?,
      opens: opsInt(counts['opens']),
      installs: opsInt(counts['installs']),
    );
  }

  Future<void> create(LinkDraft d) => _http.call(
    'POST',
    '/deep-links',
    body: {
      'code': d.code,
      'target': d.target,
      'targetRef': ?d.targetRef,
      'vertical': d.vertical,
      'city': ?d.city,
      'campaignId': ?d.campaignId,
      'utmSource': d.utmSource,
      'utmMedium': d.utmMedium,
      'utmCampaign': ?d.utmCampaign,
      'utmContent': ?d.utmContent,
      'expiresAt': ?d.expiresAt,
    },
  );

  Future<void> deactivate(String code) => _http.call('POST', '/deep-links/${Uri.encodeComponent(code)}/deactivate');
}
