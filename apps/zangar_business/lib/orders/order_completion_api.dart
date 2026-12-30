import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'orders_api.dart';

/// Completion of an order by the company (D6, ref 28). Separate from [OrdersApi] so existing fakes stay valid:
/// the order screen offers the action only when its api implements this and the server says the member may.
abstract interface class OrderCompletionApi {
  /// Whether the caller's role holds `BOOKINGS_COMPLETE` (`GET /partner/access`); any failure means no.
  Future<bool> canComplete();

  /// Completes an order in progress with a mandatory reason; the server records it on the audit trail.
  Future<Order> complete(String id, String reason);
}

/// [HttpOrdersApi] plus the completion calls. The server stays the authority (403 / 409 / 404).
class CompletableOrdersApi extends HttpOrdersApi implements OrderCompletionApi {
  CompletableOrdersApi({required super.baseUrl, required super.send, super.timeout, super.readSelfId});

  Future<bool>? _can;

  @override
  Future<bool> canComplete() => _can ??= _loadCan();

  Future<bool> _loadCan() async {
    try {
      final res = await send(() => http.Request('GET', Uri.parse('$baseUrl/api/v1/partner/access'))..headers['Accept'] = 'application/json')
          .timeout(timeout);
      if (res.statusCode != 200) return false;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      return j is Map && (j['permissions'] as List?)?.contains('BOOKINGS_COMPLETE') == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Order> complete(String id, String reason) async {
    final res = await send(() => http.Request('POST', Uri.parse('$baseUrl/api/v1/partner/booking-requests/$id/complete'))
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'reason': reason})).timeout(timeout);
    if (res.statusCode != 200) {
      var code = 'http_${res.statusCode}';
      try {
        final p = jsonDecode(utf8.decode(res.bodyBytes));
        if (p is Map) code = (p['code'] as String?) ?? code;
      } on FormatException {
        // keep the status-based code
      }
      throw OrdersApiException(res.statusCode, code);
    }
    return (await list()).firstWhere((o) => o.id == id);
  }
}

/// Whether [api] supports company completion and the caller's role may use it (false for any other api).
Future<bool> completionAllowed(OrdersApi api) => api is OrderCompletionApi ? (api as OrderCompletionApi).canComplete() : Future.value(false);

Future<Order> completeVia(OrdersApi api, String id, String reason) => (api as OrderCompletionApi).complete(id, reason);
