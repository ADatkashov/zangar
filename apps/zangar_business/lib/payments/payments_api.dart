import 'dart:convert';

import 'package:http/http.dart' as http;

import '../orders/models.dart' show OrdersApiException;
import '../orders/orders_api.dart' show AuthorizedSend;
import '../config.dart';
import 'payment_models.dart';

/// Business side of the direct-payment contract. Every answer is the server's state; the app never
/// marks anything paid or returned on its own.
abstract interface class PaymentsApi {
  Future<OrderPayment> orderPayment(String orderId);

  /// Confirms that the money arrived. [amountTenge] is the server's amount (409 `amount_mismatch`).
  Future<OrderPayment> confirm(String orderId, {required int amountTenge, required String method});

  /// Rejects the client's claim; the payment goes back to `created` with the reason.
  Future<OrderPayment> reject(String orderId, String reason);

  /// Records a manual return already made outside ZANGAR (state `sent`). [idempotencyKey] is a UUID
  /// kept across retries of one submission.
  Future<PaymentReturn> recordReturn(String intentId, {required int amountTenge, required String reason, required String method, required String idempotencyKey});

  /// States that a requested (or client-rejected) return has been sent.
  Future<PaymentReturn> sendReturn(String returnId, String method);

  Future<PaymentsPage> payments({String? status, String? from, String? to, int limit = 50, int offset = 0});

  Future<PaymentSettings> paymentSettings();
  Future<PaymentSettings> saveMethods(List<PaymentMethodSetting> methods);
  Future<PaymentSettings> setCollector(String specialistId, bool canConfirm);
}

/// Hosts that can talk about payments (the real orders API; test doubles opt in).
abstract interface class PaymentsProvider {
  PaymentsApi get payments;
}

class HttpPaymentsApi implements PaymentsApi {
  HttpPaymentsApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(String method, String path, {Object? body, Map<String, String>? headers, Set<int> ok = const {200}}) async {
    final res = await send(() {
      final r = http.Request(method, Uri.parse('$baseUrl/api/v1/partner$path'))..headers['Accept'] = 'application/json';
      r.headers.addAll(headers ?? const {});
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    }).timeout(timeout);
    if (ok.contains(res.statusCode)) return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    var code = 'http_${res.statusCode}';
    String? correlationId;
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) {
        code = (p['code'] as String?) ?? code;
        correlationId = p['correlationId'] as String?;
      }
    } on FormatException {
      // not a problem body (proxy page, cold start): keep the status-based code
    }
    throw OrdersApiException(res.statusCode, code, correlationId);
  }

  @override
  Future<OrderPayment> orderPayment(String orderId) async => OrderPayment.fromJson(await _call('GET', '/orders/$orderId/payment'));

  @override
  Future<OrderPayment> confirm(String orderId, {required int amountTenge, required String method}) async =>
      OrderPayment.fromJson(await _call('POST', '/orders/$orderId/payment/confirm', body: {'amountTenge': amountTenge, 'method': method}));

  @override
  Future<OrderPayment> reject(String orderId, String reason) async =>
      OrderPayment.fromJson(await _call('POST', '/orders/$orderId/payment/reject', body: {'reason': reason.trim()}));

  @override
  Future<PaymentReturn> recordReturn(String intentId, {required int amountTenge, required String reason, required String method, required String idempotencyKey}) async =>
      PaymentReturn.fromJson(await _call(
        'POST',
        '/payments/$intentId/returns',
        body: {'amountTenge': amountTenge, 'reason': reason.trim(), 'method': method},
        headers: {'Idempotency-Key': idempotencyKey},
        ok: const {200, 201},
      ));

  @override
  Future<PaymentReturn> sendReturn(String returnId, String method) async =>
      PaymentReturn.fromJson(await _call('POST', '/payment-returns/$returnId/send', body: {'method': method}));

  @override
  Future<PaymentsPage> payments({String? status, String? from, String? to, int limit = 50, int offset = 0}) async {
    final query = Uri(queryParameters: {'status': ?status, 'from': ?from, 'to': ?to, 'limit': '$limit', 'offset': '$offset'}).query;
    return PaymentsPage.fromJson(await _call('GET', '/payments?$query'));
  }

  @override
  Future<PaymentSettings> paymentSettings() async => PaymentSettings.fromJson(await _call('GET', '/payment-settings'));

  @override
  Future<PaymentSettings> saveMethods(List<PaymentMethodSetting> methods) async =>
      PaymentSettings.fromJson(await _call('PUT', '/payment-settings', body: {'methods': [for (final m in methods) m.toJson()]}));

  @override
  Future<PaymentSettings> setCollector(String specialistId, bool canConfirm) async =>
      PaymentSettings.fromJson(await _call('PUT', '/payment-settings/collectors/$specialistId', body: {'canConfirm': canConfirm}));
}
