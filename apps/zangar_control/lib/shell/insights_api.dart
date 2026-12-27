import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// Dashboard insights for a window of Almaty days (server aggregates only; amounts are integer tenge).
typedef DashboardInsights = ({
  int paidOrders,
  int turnoverTenge,
  int reviews,
  double? rating,
  List<({String city, int orders})> cities,
});

abstract interface class InsightsApi {
  /// The window of [days] ending [ago] days before today.
  Future<DashboardInsights> insights({required int days, required int ago});
}

DashboardInsights parseInsights(Map<String, dynamic> data) => (
  paidOrders: data['paidOrders'] as int,
  turnoverTenge: data['turnoverTenge'] as int,
  reviews: data['reviews'] as int,
  rating: (data['rating'] as num?)?.toDouble(),
  cities: [
    for (final row in (data['cities'] as List).cast<Map<String, dynamic>>())
      (city: row['city'] as String, orders: row['orders'] as int),
  ],
);

/// Mixed into the Control orders client, which already owns the base URL and the authorised sender.
mixin InsightsFetch implements InsightsApi {
  String get baseUrl;
  AuthorizedSend get send;
  Duration get timeout;

  @override
  Future<DashboardInsights> insights({
    required int days,
    required int ago,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/dashboard/insights')
        .replace(queryParameters: {'days': '$days', 'ago': '$ago'});
    final body = await controlJson(
      send,
      timeout,
      () => http.Request('GET', uri)..headers['Accept'] = 'application/json',
    );
    return parseInsights(body! as Map<String, dynamic>);
  }
}
