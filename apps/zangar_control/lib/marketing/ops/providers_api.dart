import 'ops_http.dart';

/// [kind] is `ads` or `message`; [status] is `mock`, `connected` or `not_connected`.
typedef Provider = ({String key, String kind, String name, String status});

typedef DryRunBlocker = ({String code, String message});

/// Figures a mock adapter made up; never analytics.
typedef SampleFigures = ({String label, int impressions, int clicks, int conversions});

/// An ad result fills [gateAllowed], [problems], [note] and [sample]; a message result fills [wouldSend].
typedef DryRunResult = ({
  bool mock,
  bool? gateAllowed,
  bool? wouldSend,
  List<DryRunBlocker> blockers,
  List<String> problems,
  String? note,
  SampleFigures? sample,
});

/// Whether an external integration is set up. [configuration] is `configured`, `disabled` or `not_configured`;
/// [missingSettings] are environment variable names, never values.
typedef Integration = ({
  String key,
  String kind,
  String configuration,
  bool enabled,
  List<String> missingSettings,
});

/// One server-side marketing switch.
typedef MarketingFlag = ({String key, bool enabled, DateTime? updatedAt});

List<DryRunBlocker> _blockers(Object? v) => [
  for (final b in opsRows(v))
    (code: b['code'] as String, message: b['message'] as String),
];

/// `GET /providers` and `POST /providers/{key}/dry-run`: nothing is sent or spent by either.
class ProvidersApi {
  ProvidersApi(this._http);
  final OpsHttp _http;

  Future<List<Provider>> providers() async => [
    for (final p in await _http.list('/providers')) (key: p['key'] as String, kind: p['kind'] as String, name: p['name'] as String, status: p['status'] as String),
  ];

  Future<List<Integration>> integrations() async => [
    for (final i in await _http.list('/integrations'))
      (
        key: i['key'] as String,
        kind: i['kind'] as String,
        configuration: i['configuration'] as String,
        enabled: i['enabled'] as bool,
        missingSettings: ((i['missingSettings'] as List<dynamic>?) ?? const [])
            .cast<String>(),
      ),
  ];

  Future<List<MarketingFlag>> flags() async => [
    for (final f in await _http.list('/flags'))
      (
        key: f['key'] as String,
        enabled: f['enabled'] as bool,
        updatedAt: opsTime(f['updatedAt']),
      ),
  ];

  /// Needs `ADMINS_MANAGE`.
  Future<void> setFlag(String key, {required bool enabled}) => _http.call(
    'PUT',
    '/flags/${Uri.encodeComponent(key)}',
    body: {'enabled': enabled},
  );

  /// [campaignId] is required by ad providers and ignored by message providers.
  Future<DryRunResult> dryRun(String key, {String? campaignId}) async {
    final d = await _http.object('POST', '/providers/${Uri.encodeComponent(key)}/dry-run', body: {'campaignId': ?campaignId});
    final ad = d['ad'] as Map<String, dynamic>?;
    final message = d['message'] as Map<String, dynamic>?;
    final sample = ad?['sample'] as Map<String, dynamic>?;
    return (
      mock: d['mock'] as bool,
      gateAllowed: ad?['gateAllowed'] as bool?,
      wouldSend: message?['wouldSend'] as bool?,
      blockers: _blockers((ad ?? message)?['blockers']),
      problems: [...?(ad?['validationProblems'] as List<dynamic>?)?.cast<String>()],
      note: ad?['launchNote'] as String?,
      sample: sample == null
          ? null
          : (
              label: sample['label'] as String,
              impressions: opsInt(sample['impressions']),
              clicks: opsInt(sample['clicks']),
              conversions: opsInt(sample['conversions']),
            ),
    );
  }
}
