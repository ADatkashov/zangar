import 'ops_http.dart';

/// A `null` number is one the server withheld (a small group) or could not compute; it is never read as zero.
typedef FunnelStep = ({String key, int? records, int? people});
typedef Funnel = ({String key, List<FunnelStep> steps});
typedef Unavailable = ({String metric, String reason});

/// Window and definitions of one report, as the server states them.
typedef GrowthScope = ({int minGroupSize, Map<String, String> definitions});

typedef Funnels = ({GrowthScope scope, List<Funnel> funnels, List<Unavailable> unavailable});

typedef CohortCell = ({int offset, int? customers, int? rateBps});
typedef Cohort = ({String month, int? size, List<CohortCell> months});
typedef Retention = ({GrowthScope scope, List<Cohort> cohorts});

typedef GrowthSummary = ({
  GrowthScope scope,
  int? customers,
  int? repeatCustomers,
  int? repeatRateBps,
  int? firstOrderCustomers,
  int? medianHours,
  String asOf,
  int? daily,
  int? weekly,
  int? monthly,
  int? bannerCtrBps,
  List<Unavailable> unavailable,
});

typedef ServiceValue = ({int? orders, int? withoutPrice, int? tenge});
typedef Payments = ({String mode, int? payments, int? tenge, int? refunded});
typedef Revenue = ({
  GrowthScope scope,
  ServiceValue stated,
  ServiceValue completed,
  Payments confirmed,
  List<Payments> byMode,
  int? platformTenge,
});

typedef CitySupply = ({String city, int offers, int partners, int specialists, int? orders, int? completed, int? customers, int? perSpecialistX100});
typedef SupplyDemand = ({GrowthScope scope, List<CitySupply> cities});

GrowthScope _scope(Map<String, dynamic> d) {
  final s = d['scope'] as Map<String, dynamic>;
  return (minGroupSize: opsInt(s['minGroupSize']), definitions: ((s['definitions'] ?? const <String, dynamic>{}) as Map<String, dynamic>).cast<String, String>());
}

List<Unavailable> _unavailable(Object? v) => [for (final r in opsRows(v)) (metric: r['metric'] as String, reason: r['reason'] as String)];

ServiceValue _value(Object? v) {
  final m = v as Map<String, dynamic>;
  return (orders: opsIntOrNull(m['orders']), withoutPrice: opsIntOrNull(m['ordersWithoutPrice']), tenge: opsIntOrNull(m['valueTenge']));
}

Payments _payments(Map<String, dynamic> m) => (
  mode: m['mode'] as String,
  payments: opsIntOrNull(m['payments']),
  tenge: opsIntOrNull(m['amountTenge']),
  refunded: opsIntOrNull(m['refundedTenge']),
);

/// `GET /analytics/*`: aggregates of stored first-party data.
class GrowthApi {
  GrowthApi(this._http);
  final OpsHttp _http;

  Map<String, String> _query(int days, String city) {
    final to = DateTime.now().toUtc();
    return {'from': to.subtract(Duration(days: days)).toIso8601String(), 'to': to.toIso8601String(), 'city': city};
  }

  Future<Funnels> funnels(int days, String city) async {
    final d = await _http.object('GET', '/analytics/funnels', query: _query(days, city));
    return (
      scope: _scope(d),
      funnels: [
        for (final f in opsRows(d['funnels']))
          (
            key: f['key'] as String,
            steps: [
              for (final s in opsRows(f['steps'])) (key: s['key'] as String, records: opsIntOrNull(s['records']), people: opsIntOrNull(s['people'])),
            ],
          ),
      ],
      unavailable: _unavailable(d['unavailable']),
    );
  }

  Future<Retention> retention(int months, String city) async {
    final d = await _http.object('GET', '/analytics/retention', query: {'months': '$months', 'city': city});
    return (
      scope: _scope(d),
      cohorts: [
        for (final c in opsRows(d['cohorts']))
          (
            month: c['month'] as String,
            size: opsIntOrNull(c['size']),
            months: [
              for (final m in opsRows(c['months'])) (offset: opsInt(m['offset']), customers: opsIntOrNull(m['customers']), rateBps: opsIntOrNull(m['rateBps'])),
            ],
          ),
      ],
    );
  }

  Future<GrowthSummary> summary(int days, String city) async {
    final d = await _http.object('GET', '/analytics/summary', query: _query(days, city));
    final repeat = d['repeat'] as Map<String, dynamic>;
    final first = d['timeToFirstOrder'] as Map<String, dynamic>;
    final active = d['activeCustomers'] as Map<String, dynamic>;
    return (
      scope: _scope(d),
      customers: opsIntOrNull(repeat['customers']),
      repeatCustomers: opsIntOrNull(repeat['repeatCustomers']),
      repeatRateBps: opsIntOrNull(repeat['rateBps']),
      firstOrderCustomers: opsIntOrNull(first['customers']),
      medianHours: opsIntOrNull(first['medianHours']),
      asOf: active['asOf'] as String,
      daily: opsIntOrNull(active['daily']),
      weekly: opsIntOrNull(active['weekly']),
      monthly: opsIntOrNull(active['monthly']),
      bannerCtrBps: opsIntOrNull(d['bannerCtrBps']),
      unavailable: _unavailable(d['unavailable']),
    );
  }

  Future<Revenue> revenue(int days, String city) async {
    final d = await _http.object('GET', '/analytics/revenue', query: _query(days, city));
    return (
      scope: _scope(d),
      stated: _value(d['statedServiceValue']),
      completed: _value(d['completedServiceValue']),
      confirmed: _payments(d['confirmedPayments'] as Map<String, dynamic>),
      byMode: [for (final m in opsRows(d['confirmedPaymentsByMode'])) _payments(m)],
      platformTenge: opsIntOrNull(d['platformRevenueTenge']),
    );
  }

  Future<SupplyDemand> supplyDemand(int days, [String city = '']) async {
    final d = await _http.object('GET', '/analytics/supply-demand', query: _query(days, city));
    return (
      scope: _scope(d),
      cities: [
        for (final c in opsRows(d['cities']))
          (
            city: c['city'] as String,
            offers: opsInt(c['activeOffers']),
            partners: opsInt(c['partners']),
            specialists: opsInt(c['activeSpecialists']),
            orders: opsIntOrNull(c['orders']),
            completed: opsIntOrNull(c['completedOrders']),
            customers: opsIntOrNull(c['customers']),
            perSpecialistX100: opsIntOrNull(c['ordersPerSpecialistX100']),
          ),
      ],
    );
  }
}
