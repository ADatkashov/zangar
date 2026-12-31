import 'ops_http.dart';

typedef AiSettings = ({
  int autonomyLevel,
  bool emergencyStop,
  bool externalOpsEnabled,
  bool autopilotEnabled,
  int monthlyLimitMicroUsd,
  int maxDailySpendTenge,
  int maxTotalSpendTenge,
  String? updatedBy,
  DateTime? updatedAt,
});

typedef AiUsage = ({int monthMicroUsd, int monthLimitMicroUsd, int requests, int mockRequests});

AiSettings _settings(Map<String, dynamic> d) => (
  autonomyLevel: opsInt(d['autonomyLevel']),
  emergencyStop: d['emergencyStop'] as bool,
  externalOpsEnabled: d['externalOpsEnabled'] as bool,
  autopilotEnabled: d['autopilotEnabled'] as bool,
  monthlyLimitMicroUsd: opsInt(d['monthlyLimitMicroUsd']),
  maxDailySpendTenge: opsInt(d['maxDailySpendTenge']),
  maxTotalSpendTenge: opsInt(d['maxTotalSpendTenge']),
  updatedBy: d['updatedBy'] as String?,
  updatedAt: opsTime(d['updatedAt']),
);

/// The owner's AI limits and this month's usage. Writing needs `ADMINS_MANAGE`.
class AiSettingsApi {
  AiSettingsApi(this._http);
  final OpsHttp _http;

  Future<({AiSettings settings, AiUsage usage})> read() async {
    final s = await _http.object('GET', '/ai/settings');
    final u = await _http.object('GET', '/ai/usage');
    return (
      settings: _settings(s),
      usage: (
        monthMicroUsd: opsInt(u['monthMicroUsd']),
        monthLimitMicroUsd: opsInt(u['monthLimitMicroUsd']),
        requests: opsInt(u['requestsThisMonth']),
        mockRequests: opsInt(u['mockRequestsThisMonth']),
      ),
    );
  }

  Future<void> update({
    required int autonomyLevel,
    required bool emergencyStop,
    required bool externalOpsEnabled,
    required bool autopilotEnabled,
    required int monthlyLimitMicroUsd,
    required int maxDailySpendTenge,
    required int maxTotalSpendTenge,
  }) => _http.call(
    'PUT',
    '/ai/settings',
    body: {
      'autonomyLevel': autonomyLevel,
      'emergencyStop': emergencyStop,
      'externalOpsEnabled': externalOpsEnabled,
      'autopilotEnabled': autopilotEnabled,
      'monthlyLimitMicroUsd': monthlyLimitMicroUsd,
      'maxDailySpendTenge': maxDailySpendTenge,
      'maxTotalSpendTenge': maxTotalSpendTenge,
    },
  );
}
