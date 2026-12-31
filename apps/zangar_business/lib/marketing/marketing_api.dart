import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../config.dart';
import '../orders/orders_api.dart';

/// The company's marketing (`/partner/marketing`): its own figures and its own partner-funded promo codes.
/// The company is resolved by the server from the token.
abstract interface class MarketingApi {
  Future<MarketingStats> stats(DateTime from);
  Future<List<PromoCode>> promos();
  Future<PromoCode> create(PromoDraft draft);
  Future<PromoCode> deactivate(String id);
  Future<List<PromoRedemption>> redemptions(String id);
}

/// Test doubles of the orders API provide their own marketing client through this.
abstract interface class MarketingProvider {
  MarketingApi get marketing;
}

/// The marketing client of a host: the real orders API shares its session.
MarketingApi? marketingOf(Object api) => switch (api) {
  MarketingProvider p => p.marketing,
  HttpOrdersApi h => HttpMarketingApi(baseUrl: h.baseUrl, send: h.send, timeout: h.timeout),
  _ => null,
};

class MarketingException implements Exception {
  const MarketingException(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => 'MarketingException($status, $code)';
}

int _int(Object? v) => (v as num).toInt();
int? _maybe(Object? v) => (v as num?)?.toInt();

/// Customer counts are null when the server withholds a small group.
class MarketingStats {
  MarketingStats.fromJson(Map<String, dynamic> j)
    : created = _int(j['orders']['created']),
      completed = _int(j['orders']['completed']),
      cancelled = _int(j['orders']['cancelled']),
      withPromo = _int(j['orders']['withPromo']),
      customers = _maybe(j['acquisition']['customers']),
      newCustomers = _maybe(j['acquisition']['newCustomers']),
      returningCustomers = _maybe(j['acquisition']['returningCustomers']),
      repeatCustomers = _maybe(j['acquisition']['repeatCustomers']),
      repeatRateBps = _maybe(j['acquisition']['repeatRateBps']),
      money = j['money'] == null ? null : MarketingMoney.fromJson(j['money'] as Map<String, dynamic>),
      minGroupSize = _int(j['minGroupSize']);

  final int created, completed, cancelled, withPromo, minGroupSize;
  final int? customers, newCustomers, returningCustomers, repeatCustomers, repeatRateBps;

  /// Null for a member without finance access.
  final MarketingMoney? money;
}

class MarketingMoney {
  MarketingMoney.fromJson(Map<String, dynamic> j)
    : statedValue = _int(j['statedServiceValueTenge']),
      ordersWithoutPrice = _int(j['ordersWithoutPrice']),
      completedValue = _int(j['completedServiceValueTenge']),
      confirmedPayments = _int(j['confirmedPayments']),
      confirmedAmount = _int(j['confirmedAmountTenge']),
      refunded = _int(j['refundedTenge']);

  final int statedValue, ordersWithoutPrice, completedValue, confirmedPayments, confirmedAmount, refunded;
}

class PromoCode {
  PromoCode.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      code = j['code'] as String,
      kind = j['kind'] as String,
      value = _int(j['value']),
      audienceRule = j['audienceRule'] as String,
      minOrder = _int(j['minOrderTenge']),
      maxDiscount = _maybe(j['maxDiscountTenge']),
      startsAt = CityTime.parse(j['startsAt'] as String),
      endsAt = CityTime.parse(j['endsAt'] as String),
      totalLimit = _maybe(j['totalLimit']),
      perUserLimit = _int(j['perUserLimit']),
      budget = _maybe(j['budgetTenge']),
      reserved = _int(j['reservedTenge']),
      spent = _int(j['spentTenge']),
      active = j['active'] as bool,
      redemptions = _int(j['redemptions']);

  final String id, code, kind, audienceRule;
  final int value, minOrder, perUserLimit, reserved, spent, redemptions;
  final int? maxDiscount, totalLimit, budget;
  final DateTime startsAt, endsAt;
  final bool active;
}

class PromoRedemption {
  PromoRedemption.fromJson(Map<String, dynamic> j)
    : status = j['status'] as String,
      orderAmount = _int(j['orderAmountTenge']),
      discount = _int(j['discountTenge']),
      createdAt = CityTime.parse(j['createdAt'] as String);

  final String status;
  final int orderAmount, discount;
  final DateTime createdAt;
}

/// What a company may set; funding and company are fixed by the server.
class PromoDraft {
  const PromoDraft({
    required this.code,
    required this.kind,
    required this.value,
    required this.audienceRule,
    required this.startsAt,
    required this.endsAt,
    this.minOrder,
    this.maxDiscount,
    this.totalLimit,
    this.perUserLimit,
    this.budget,
  });

  final String code, kind, audienceRule;
  final int value;

  /// Wall clock of the service city.
  final DateTime startsAt, endsAt;
  final int? minOrder, maxDiscount, totalLimit, perUserLimit, budget;

  Map<String, Object> toJson() => {
    'code': code,
    'kind': kind,
    'value': value,
    'audienceRule': audienceRule,
    'startsAt': CityTime.toWire(startsAt),
    'endsAt': CityTime.toWire(endsAt),
    'minOrderTenge': ?minOrder,
    'maxDiscountTenge': ?maxDiscount,
    'totalLimit': ?totalLimit,
    'perUserLimit': ?perUserLimit,
    'budgetTenge': ?budget,
  };
}

class HttpMarketingApi implements MarketingApi {
  HttpMarketingApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, {Object? body, int ok = 200}) async {
    final res = await send(() {
      final r = http.Request(method, Uri.parse('$baseUrl/api/v1/partner/marketing$path'))..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    }).timeout(timeout);
    if (res.statusCode == ok) return jsonDecode(utf8.decode(res.bodyBytes));
    var code = 'http_${res.statusCode}';
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) code = (p['code'] as String?) ?? code;
    } on FormatException {
      // not a problem body (proxy page, cold start): keep the status-based code
    }
    throw MarketingException(res.statusCode, code);
  }

  static List<T> _list<T>(Object? body, T Function(Map<String, dynamic>) read) => [
    for (final j in body as List<dynamic>) read(j as Map<String, dynamic>),
  ];

  @override
  Future<MarketingStats> stats(DateTime from) async {
    final query = Uri(queryParameters: {'from': from.toUtc().toIso8601String()}).query;
    return MarketingStats.fromJson(await _call('GET', '/stats?$query') as Map<String, dynamic>);
  }

  @override
  Future<List<PromoCode>> promos() async => _list(await _call('GET', '/promos'), PromoCode.fromJson);

  @override
  Future<PromoCode> create(PromoDraft draft) async =>
      PromoCode.fromJson(await _call('POST', '/promos', body: draft.toJson(), ok: 201) as Map<String, dynamic>);

  @override
  Future<PromoCode> deactivate(String id) async =>
      PromoCode.fromJson(await _call('POST', '/promos/$id/deactivate') as Map<String, dynamic>);

  @override
  Future<List<PromoRedemption>> redemptions(String id) async =>
      _list(await _call('GET', '/promos/$id/redemptions'), PromoRedemption.fromJson);
}
