import 'dart:convert';

import '../config.dart';

import 'package:http/http.dart' as http;

import 'models.dart' show OrdersApiException;
import 'orders_api.dart' show AuthorizedSend, HttpOrdersApi, OrdersApi;

/// Photos of the problem that the customer attached to their own order. Read-only for the company.
/// Kept apart from [OrdersApi] like the work report; [forOrders] resolves an implementation or null.
abstract class ProblemPhotosApi {
  /// Ids of the uploaded photos, oldest first.
  Future<List<String>> problemPhotos(String orderId);

  /// A fresh short-lived read URL. A credential: ask on every view, never store or log it.
  Future<String> problemPhotoUrl(String orderId, String photoId);

  static ProblemPhotosApi? forOrders(OrdersApi api) {
    if (api is ProblemPhotosApi) return api as ProblemPhotosApi;
    if (api is HttpOrdersApi) return HttpProblemPhotosApi(baseUrl: api.baseUrl, send: api.send, timeout: api.timeout);
    return null;
  }
}

class HttpProblemPhotosApi implements ProblemPhotosApi {
  HttpProblemPhotosApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _get(String path) async {
    final res = await send(() => http.Request('GET', Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json').timeout(timeout);
    if (res.statusCode != 200) throw OrdersApiException(res.statusCode, 'http_${res.statusCode}', null);
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  @override
  Future<List<String>> problemPhotos(String orderId) async {
    final body = await _get('/api/v1/partner/booking-requests/$orderId/problem-photos');
    return [
      for (final j in body as List<dynamic>)
        if ((j as Map<String, dynamic>)['status'] == 'uploaded') j['id'] as String,
    ];
  }

  @override
  Future<String> problemPhotoUrl(String orderId, String photoId) async {
    final j = await _get('/api/v1/partner/booking-requests/$orderId/problem-photos/$photoId/view') as Map<String, dynamic>;
    return j['url'] as String;
  }
}
