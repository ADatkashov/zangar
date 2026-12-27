import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Marketing Center read models (slots 081, 082, 085, 087). Every field maps one-to-one to the Home Services contract
/// (`/api/v1/control/marketing/{dashboard,promos/page,campaigns/page,mailings}`); a value the server cannot compute is
/// null or listed in `unavailable` and must be shown as an honest absence, never invented.
typedef MktKpi = ({int value, int previous});

typedef MktSeriesPoint = ({String day, int impressions, int clicks, int orders});

typedef MktBannerRow = ({
  String id,
  String title,
  bool hasImage,
  int impressions,
  int clicks,
  int? ctrBps,
});

typedef MktActivity = ({DateTime at, String type, String title, String result});

typedef MarketingDashboard = ({
  MktKpi impressions,
  MktKpi clicks,
  MktKpi marketingOrders,
  MktKpi promoUses,
  int? conversionBps,
  int? previousConversionBps,
  List<MktSeriesPoint> series,
  Map<String, int> sources,
  List<MktBannerRow> banners,
  List<MktActivity> activities,
  List<({String metric, String reason})> unavailable,
});

typedef MktPage<T> = ({
  List<T> items,
  int total,
  Map<String, int> counts,
  int offset,
  int limit,
});

typedef MktPromoRow = ({
  String id,
  String code,
  String kind,
  int value,
  String audienceRule,
  String? serviceCode,
  int minOrderTenge,
  int? totalLimit,
  int perUserLimit,
  int used,
  int? budgetTenge,
  int spentTenge,
  DateTime startsAt,
  DateTime endsAt,
  String status,
});

typedef MktCampaignRow = ({
  String id,
  String name,
  String objective,
  String channel,
  String status,
  String approvalStatus,
  DateTime? startsAt,
  DateTime? endsAt,
  int budgetTotalTenge,
  int spentTenge,
  int views,
  int orders,
});

typedef MktCampaignPage = ({
  MktPage<MktCampaignRow> page,
  int budgetTotalTenge,
  int spentTenge,
});

typedef MktMailingRow = ({
  String id,
  String name,
  String channel,
  String status,
  String approvalStatus,
  DateTime? startsAt,
  String? audience,
  int sent,
  int failed,
  int noDevice,
  int opened,
  bool deliverable,
});

typedef MktMailingPage = ({
  MktPage<MktMailingRow> page,
  int sent,
  int failed,
  int opened,
  int? openRateBps,
  List<String> unavailable,
});

abstract interface class MarketingCenterApi {
  Future<MarketingDashboard> dashboard({DateTime? from, DateTime? to});

  /// [status] is active | scheduled | completed | disabled, '' for all.
  Future<MktPage<MktPromoRow>> promos({
    String status = '',
    String kind = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  });

  Future<MktCampaignPage> campaigns({
    String status = '',
    String channel = '',
    String objective = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  });

  Future<MktMailingPage> mailings({
    String channel = '',
    String status = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  });
}

int _i(Object? v) => (v as num?)?.toInt() ?? 0;

int? _iOrNull(Object? v) => (v as num?)?.toInt();

DateTime? _at(Object? v) =>
    v == null ? null : HttpDisputesApi.wall(v as String);

MktKpi _kpi(Object? v) {
  final m = v as Map<String, dynamic>;
  return (value: _i(m['value']), previous: _i(m['previous']));
}

Map<String, int> _counts(Object? v) => {
  for (final e in (v as Map<String, dynamic>).entries) e.key: _i(e.value),
};

List<Map<String, dynamic>> _rows(Object? v) =>
    (v as List<dynamic>).cast<Map<String, dynamic>>();

MarketingDashboard parseMarketingDashboard(Map<String, dynamic> d) {
  final k = d['kpis'] as Map<String, dynamic>;
  return (
    impressions: _kpi(k['impressions']),
    clicks: _kpi(k['clicks']),
    marketingOrders: _kpi(k['marketingOrders']),
    promoUses: _kpi(k['promoUses']),
    conversionBps: _iOrNull(k['conversionBps']),
    previousConversionBps: _iOrNull(k['previousConversionBps']),
    series: [
      for (final p in _rows(d['series']))
        (
          day: p['day'] as String,
          impressions: _i(p['impressions']),
          clicks: _i(p['clicks']),
          orders: _i(p['orders']),
        ),
    ],
    sources: {
      for (final s in _rows(d['sources'])) s['key'] as String: _i(s['orders']),
    },
    banners: [
      for (final b in _rows(d['banners']))
        (
          id: b['id'] as String,
          title: b['title'] as String,
          hasImage: b['hasImage'] as bool? ?? false,
          impressions: _i(b['impressions']),
          clicks: _i(b['clicks']),
          ctrBps: _iOrNull(b['ctrBps']),
        ),
    ],
    activities: [
      for (final a in _rows(d['activities']))
        (
          at: HttpDisputesApi.wall(a['at'] as String),
          type: a['type'] as String,
          title: a['title'] as String,
          result: a['result'] as String,
        ),
    ],
    unavailable: [
      for (final u in _rows(d['unavailable']))
        (metric: u['metric'] as String, reason: u['reason'] as String),
    ],
  );
}

MktPage<T> _page<T>(
  Map<String, dynamic> p,
  T Function(Map<String, dynamic>) row,
) => (
  items: [for (final r in _rows(p['items'])) row(r)],
  total: _i(p['total']),
  counts: _counts(p['counts']),
  offset: _i(p['offset']),
  limit: _i(p['limit']),
);

MktPromoRow _promo(Map<String, dynamic> r) => (
  id: r['id'] as String,
  code: r['code'] as String,
  kind: r['kind'] as String,
  value: _i(r['value']),
  audienceRule: r['audienceRule'] as String,
  serviceCode: r['serviceCode'] as String?,
  minOrderTenge: _i(r['minOrderTenge']),
  totalLimit: _iOrNull(r['totalLimit']),
  perUserLimit: _i(r['perUserLimit']),
  used: _i(r['used']),
  budgetTenge: _iOrNull(r['budgetTenge']),
  spentTenge: _i(r['spentTenge']),
  startsAt: HttpDisputesApi.wall(r['startsAt'] as String),
  endsAt: HttpDisputesApi.wall(r['endsAt'] as String),
  status: r['status'] as String,
);

MktCampaignRow _campaign(Map<String, dynamic> r) => (
  id: r['id'] as String,
  name: r['name'] as String,
  objective: r['objective'] as String,
  channel: r['channel'] as String,
  status: r['status'] as String,
  approvalStatus: r['approvalStatus'] as String,
  startsAt: _at(r['startsAt']),
  endsAt: _at(r['endsAt']),
  budgetTotalTenge: _i(r['budgetTotalTenge']),
  spentTenge: _i(r['spentTenge']),
  views: _i(r['views']),
  orders: _i(r['orders']),
);

MktMailingRow _mailing(Map<String, dynamic> r) => (
  id: r['id'] as String,
  name: r['name'] as String,
  channel: r['channel'] as String,
  status: r['status'] as String,
  approvalStatus: r['approvalStatus'] as String,
  startsAt: _at(r['startsAt']),
  audience: r['audience'] as String?,
  sent: _i(r['sent']),
  failed: _i(r['failed']),
  noDevice: _i(r['noDevice']),
  opened: _i(r['opened']),
  deliverable: r['deliverable'] as bool? ?? false,
);

MktPage<MktPromoRow> parsePromoPage(Map<String, dynamic> d) =>
    _page(d, _promo);

MktCampaignPage parseCampaignPage(Map<String, dynamic> d) {
  final t = d['totals'] as Map<String, dynamic>;
  return (
    page: _page(d['page'] as Map<String, dynamic>, _campaign),
    budgetTotalTenge: _i(t['budgetTotalTenge']),
    spentTenge: _i(t['spentTenge']),
  );
}

MktMailingPage parseMailingPage(Map<String, dynamic> d) {
  final t = d['totals'] as Map<String, dynamic>;
  return (
    page: _page(d['page'] as Map<String, dynamic>, _mailing),
    sent: _i(t['sent']),
    failed: _i(t['failed']),
    opened: _i(t['opened']),
    openRateBps: _iOrNull(t['openRateBps']),
    unavailable: (d['unavailable'] as List<dynamic>).cast<String>(),
  );
}

/// HTTP client for the Marketing Center. The role and audience are enforced by the server.
class HttpMarketingCenterApi implements MarketingCenterApi {
  HttpMarketingCenterApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/control/marketing$path',
    ).replace(queryParameters: query.isEmpty ? null : query);
    final body = await controlJson(
      send,
      timeout,
      () => http.Request('GET', uri)..headers['Accept'] = 'application/json',
    );
    return body! as Map<String, dynamic>;
  }

  static Map<String, String> _paged(
    Map<String, String> filters,
    int offset,
    int limit,
  ) => {
    for (final e in filters.entries)
      if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    'offset': '$offset',
    'limit': '$limit',
  };

  @override
  Future<MarketingDashboard> dashboard({DateTime? from, DateTime? to}) async =>
      parseMarketingDashboard(
        await _get('/dashboard', {
          if (from != null) 'from': from.toUtc().toIso8601String(),
          if (to != null) 'to': to.toUtc().toIso8601String(),
        }),
      );

  @override
  Future<MktPage<MktPromoRow>> promos({
    String status = '',
    String kind = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  }) async => parsePromoPage(
    await _get(
      '/promos/page',
      _paged({'status': status, 'kind': kind, 'q': q}, offset, limit),
    ),
  );

  @override
  Future<MktCampaignPage> campaigns({
    String status = '',
    String channel = '',
    String objective = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  }) async => parseCampaignPage(
    await _get(
      '/campaigns/page',
      _paged(
        {'status': status, 'channel': channel, 'objective': objective, 'q': q},
        offset,
        limit,
      ),
    ),
  );

  @override
  Future<MktMailingPage> mailings({
    String channel = '',
    String status = '',
    String q = '',
    int offset = 0,
    int limit = 20,
  }) async => parseMailingPage(
    await _get(
      '/mailings',
      _paged({'channel': channel, 'status': status, 'q': q}, offset, limit),
    ),
  );
}
