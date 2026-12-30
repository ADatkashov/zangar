import 'ops_http.dart';

typedef BudgetLine = ({String scope, String key, int limit, int actual, int remaining, int? usedPercent, String? alert, int? forecast});

typedef BudgetReport = ({
  String month,
  bool emergencyStop,
  bool adsPaidEnabled,
  List<BudgetLine> lines,
  List<BudgetLine> alerts,
  String? forecastUnavailableReason,
});

typedef SpendEntry = ({
  int id,
  String spentOn,
  int amount,
  String channel,
  String? campaignId,
  String? city,
  String? service,
  String source,
  String sourceNote,
  int? correctsId,
});

typedef JournalEntry = ({String action, String? scope, String? key, String? month, int? oldAmount, int? newAmount, String? note, DateTime? at});

typedef StopState = ({bool engaged, String? reason, DateTime? changedAt, int paused});

typedef SpendGate = ({
  bool paid,
  bool allowed,
  List<({String code, String message})> blockers,
  ({int amount, String? note, DateTime? at})? confirmation,
});

typedef CalendarEntry = ({String type, String id, String title, DateTime? startsAt, DateTime? endsAt, String status, String? channel});

typedef MarketingCalendar = ({List<CalendarEntry> items, bool truncated});

/// Channels whose campaigns spend external money (server `PaidChannels`).
const paidChannels = ['google_ads', 'meta_ads', 'tiktok_ads', 'influencer'];

BudgetLine _line(Map<String, dynamic> r) => (
  scope: r['scope'] as String,
  key: (r['key'] as String?) ?? '',
  limit: opsInt(r['limitTenge']),
  actual: opsInt(r['actualTenge']),
  remaining: opsInt(r['remainingTenge']),
  usedPercent: opsIntOrNull(r['usedPercent']),
  alert: r['alert'] as String?,
  forecast: opsIntOrNull(r['forecastTenge']),
);

BudgetReport _report(Map<String, dynamic> d) => (
  month: d['month'] as String,
  emergencyStop: d['emergencyStop'] as bool,
  adsPaidEnabled: d['adsPaidEnabled'] as bool,
  lines: [for (final r in opsRows(d['lines'])) _line(r)],
  alerts: [for (final r in opsRows(d['alerts'])) _line(r)],
  forecastUnavailableReason: d['forecastUnavailableReason'] as String?,
);

StopState _stop(Map<String, dynamic> d) => (
  engaged: d['engaged'] as bool,
  reason: d['reason'] as String?,
  changedAt: opsTime(d['changedAt']),
  paused: (d['pausedCampaigns'] as List<dynamic>?)?.length ?? 0,
);

SpendGate _gate(Map<String, dynamic> d) {
  final c = d['confirmation'] as Map<String, dynamic>?;
  return (
    paid: d['paid'] as bool,
    allowed: d['allowed'] as bool,
    blockers: [for (final b in opsRows(d['blockers'])) (code: b['code'] as String, message: (b['message'] as String?) ?? '')],
    confirmation: c == null ? null : (amount: opsInt(c['amountTenge']), note: c['note'] as String?, at: opsTime(c['confirmedAt'])),
  );
}

/// Budgets, spend journal, emergency stop, spend gate and calendar (docs/marketing/BUDGET_POLICY.md).
class BudgetApi {
  BudgetApi(this._http);
  final OpsHttp _http;

  Future<BudgetReport> budgets(String month) async => _report(await _http.object('GET', '/budgets', query: {'month': month}));

  Future<void> setLimit({required String scope, String key = '', required String month, required int amount, String note = ''}) =>
      _http.call('PUT', '/budgets', body: {
        'scope': scope,
        if (key.isNotEmpty) 'key': key,
        'month': month,
        'amountTenge': amount,
        if (note.isNotEmpty) 'note': note,
      });

  Future<List<JournalEntry>> journal() async => [
    for (final r in await _http.list('/budgets/journal'))
      (
        action: r['action'] as String,
        scope: r['scope'] as String?,
        key: r['key'] as String?,
        month: r['month'] as String?,
        oldAmount: opsIntOrNull(r['oldAmountTenge']),
        newAmount: opsIntOrNull(r['newAmountTenge']),
        note: r['note'] as String?,
        at: opsTime(r['at']),
      ),
  ];

  Future<List<SpendEntry>> spend(String month) async => [
    for (final r in await _http.list('/spend', query: {'month': month}))
      (
        id: opsInt(r['id']),
        spentOn: r['spentOn'] as String,
        amount: opsInt(r['amountTenge']),
        channel: (r['channel'] as String?) ?? '',
        campaignId: r['campaignId'] as String?,
        city: r['city'] as String?,
        service: r['service'] as String?,
        source: r['source'] as String,
        sourceNote: (r['sourceNote'] as String?) ?? '',
        correctsId: opsIntOrNull(r['correctsId']),
      ),
  ];

  /// [fields] follows `POST /spend`; the idempotency key is kept by the caller so a retry never doubles the entry.
  Future<void> recordSpend(Map<String, Object> fields) => _http.call('POST', '/spend', body: fields);

  Future<StopState> stopState() async => _stop(await _http.object('GET', '/emergency-stop'));
  Future<StopState> engageStop(String reason) async => _stop(await _http.object('POST', '/emergency-stop/engage', body: {'reason': reason}));
  Future<StopState> releaseStop(String reason) async => _stop(await _http.object('POST', '/emergency-stop/release', body: {'reason': reason}));

  Future<SpendGate> spendGate(String campaignId) async => _gate(await _http.object('GET', '/campaigns/$campaignId/spend-gate'));

  Future<SpendGate> confirmSpend(String campaignId, int amount, String note) async => _gate(
    await _http.object('POST', '/campaigns/$campaignId/spend-confirmation', body: {'amountTenge': amount, if (note.isNotEmpty) 'note': note}),
  );

  Future<MarketingCalendar> calendar(DateTime from, DateTime to) async {
    final d = await _http.object('GET', '/calendar', query: {'from': from.toUtc().toIso8601String(), 'to': to.toUtc().toIso8601String()});
    return (
      items: [
        for (final r in opsRows(d['items']))
          (
            type: r['type'] as String,
            id: r['id'] as String,
            title: r['title'] as String,
            startsAt: opsTime(r['startsAt']),
            endsAt: opsTime(r['endsAt']),
            status: (r['status'] as String?) ?? '',
            channel: r['channel'] as String?,
          ),
      ],
      truncated: (d['truncated'] as bool?) ?? false,
    );
  }
}
