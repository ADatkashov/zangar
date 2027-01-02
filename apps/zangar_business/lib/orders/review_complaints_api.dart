import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'orders_api.dart';

/// The company's complaint about a review of one of its own orders.
abstract interface class ReviewComplaintsApi {
  /// Asks Control to check the review; returns the complaint number (`C-000123`). One open complaint per review
  /// (409 `complaint_open`). The partner contract has no way to read complaints back.
  Future<String> complain(String reviewId, {required String reason, String comment = ''});
}

/// The complaints client that shares [api]'s server and session; null for a host without one.
ReviewComplaintsApi? reviewComplaintsOf(OrdersApi api) => switch (api) {
      ReviewComplaintsApi own => own,
      HttpOrdersApi server => HttpReviewComplaintsApi(baseUrl: server.baseUrl, send: server.send, timeout: server.timeout),
      _ => null,
    };

class HttpReviewComplaintsApi implements ReviewComplaintsApi {
  HttpReviewComplaintsApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 15)});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<String> complain(String reviewId, {required String reason, String comment = ''}) async {
    final res = await send(() => http.Request('POST', Uri.parse('$baseUrl/api/v1/partner/reviews/$reviewId/complaints'))
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'reason': reason, if (comment.trim().isNotEmpty) 'comment': comment.trim()})).timeout(timeout);
    if (res.statusCode == 201) return (jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['number'] as String;
    throw OrdersApiException(res.statusCode, _code(res.bodyBytes) ?? 'http_${res.statusCode}');
  }

  /// The problem code, or null for a body that is not a problem (proxy page, cold start).
  static String? _code(List<int> body) {
    try {
      final problem = jsonDecode(utf8.decode(body));
      return problem is Map ? problem['code'] as String? : null;
    } on FormatException {
      return null;
    }
  }
}
