import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_business/marketing/marketing_api.dart';

/// Stand-in for `/partner/marketing` with the JSON shapes of the Home Services contract. All figures are made-up test data.
class MarketingServer {
  MarketingServer({this.finance = true, this.enabled = true, List<Map<String, Object?>>? codes}) : codes = codes ?? [promoJson()];

  final bool finance;
  bool enabled;
  bool offline = false;
  int? failStatus;
  String? failNext;
  List<Map<String, Object?>> codes;
  List<Map<String, Object?>> history = [
    {'id': 'r1', 'status': 'reserved', 'orderAmountTenge': 15000, 'discountTenge': 1500, 'createdAt': '2026-12-20T10:00:00+05:00'},
  ];
  final requests = <http.Request>[];

  late final MarketingApi api = HttpMarketingApi(baseUrl: 'https://api.test', send: (build) async => _handle(build() as http.Request));

  List<http.Request> get writes => [for (final r in requests) if (r.method != 'GET') r];

  static Map<String, Object?> promoJson({String id = 'c1', String code = 'TEST10', bool active = true, String endsAt = '2099-12-31T23:59:00+05:00'}) => {
    'id': id,
    'code': code,
    'kind': 'percent',
    'value': 10,
    'audienceRule': 'first_order',
    'minOrderTenge': 5000,
    'maxDiscountTenge': 3000,
    'startsAt': '2026-12-01T00:00:00+05:00',
    'endsAt': endsAt,
    'totalLimit': 100,
    'perUserLimit': 1,
    'budgetTenge': 50000,
    'reservedTenge': 1500,
    'spentTenge': 0,
    'funding': 'partner',
    'active': active,
    'redemptions': 1,
  };

  http.Response _json(Object? value, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(value)), code);

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    if (offline) throw http.ClientException('offline');
    if (failStatus != null) return _json({'code': 'insufficient_role'}, failStatus!);
    final path = r.url.path.replaceFirst('/api/v1/partner/marketing', '');
    if (path == '/stats') {
      return _json({
        'from': 'x',
        'to': 'y',
        'orders': {'created': 42, 'completed': 31, 'cancelled': 4, 'withPromo': 2},
        'acquisition': {'customers': 27, 'newCustomers': null, 'returningCustomers': null, 'repeatCustomers': 9, 'repeatRateBps': 3333},
        'money': finance
            ? {
                'statedServiceValueTenge': 480000,
                'ordersWithoutPrice': 3,
                'completedServiceValueTenge': 390000,
                'confirmedPayments': 25,
                'confirmedAmountTenge': 350000,
                'refundedTenge': 0,
              }
            : null,
        'minGroupSize': 5,
        'definitions': <String, String>{},
      });
    }
    if (!enabled) return _json({'code': 'feature_disabled'}, 404);
    if (r.method == 'POST' && failNext != null) {
      final code = failNext!;
      failNext = null;
      return _json({'code': code}, 409);
    }
    if (path == '/promos' && r.method == 'GET') return _json(codes);
    if (path == '/promos') {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      final created = {...promoJson(id: 'c2'), ...body, 'redemptions': 0, 'reservedTenge': 0};
      codes = [...codes, created.cast<String, Object?>()];
      return _json(codes.last, 201);
    }
    if (path.endsWith('/deactivate')) {
      codes = [{...codes.first, 'active': false}, ...codes.skip(1)];
      return _json(codes.first);
    }
    if (path.endsWith('/redemptions')) return _json(history);
    return _json({'code': 'not_found'}, 404);
  }
}
