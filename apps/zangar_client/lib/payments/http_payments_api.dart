import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import 'payments_api.dart';

class HttpPaymentsApi implements PaymentsApi, PromoApi {
  const HttpPaymentsApi(this.transport);

  final BookingTransport transport;

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async {
    try {
      return PaymentIntent.fromJson(
        await transport.json(() => transport.get(transport.uri('/api/v1/me/orders/$orderId/payment'))) as Map<String, dynamic>,
      );
    } on BookingApiException catch (e) {
      if (e.status == 404 && e.code == 'payment_not_found') return null;
      rethrow;
    }
  }

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/orders/$orderId/payment-intents'))
        ..headers['Accept'] = 'application/json'
        ..headers['Idempotency-Key'] = idempotencyKey,
      ok: const {200, 201},
    );
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/payments/$intentId/confirm'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/json'
        ..body = jsonEncode({'paymentMethodId': ?methodId}),
    );
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<PaymentIntent> cancel(String intentId) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/payments/$intentId/cancel'))..headers['Accept'] = 'application/json',
    );
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<List<PaymentIntent>> payments() async {
    final list = await transport.json(() => transport.get(transport.uri('/api/v1/me/payments'))) as List<dynamic>;
    return [for (final j in list) PaymentIntent.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<List<PaymentMethod>> methods() async {
    final list = await transport.json(() => transport.get(transport.uri('/api/v1/me/payment-methods'))) as List<dynamic>;
    return [for (final j in list) PaymentMethod.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/payment-methods'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/json'
        ..body = jsonEncode({'brand': brand, 'last4': last4}),
    );
    return PaymentMethod.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<void> deleteMethod(String methodId) async {
    await transport.json(
      () => http.Request('DELETE', transport.uri('/api/v1/me/payment-methods/$methodId'))..headers['Accept'] = 'application/json',
      ok: const {200, 204},
    );
  }

  Future<Map<String, dynamic>> _object(http.BaseRequest Function() build, {Set<int> ok = const {200, 201}}) async =>
      await transport.json(build, ok: ok) as Map<String, dynamic>;

  http.Request _post(String path, [Map<String, Object?>? body]) {
    final r = http.Request('POST', transport.uri(path))..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  }

  @override
  Future<void> applyPromo(String orderId, String code, String idempotencyKey) async {
    await transport.json(() => _post('/api/v1/me/marketing/orders/$orderId/promo', {'code': code})..headers['Idempotency-Key'] = idempotencyKey);
  }

  @override
  Future<void> removePromo(String orderId) async {
    await transport.json(
      () => http.Request('DELETE', transport.uri('/api/v1/me/marketing/orders/$orderId/promo'))..headers['Accept'] = 'application/json',
      ok: const {200, 204},
    );
  }

  @override
  Future<PaymentConfig> paymentConfig() async => PaymentConfig.fromJson(await _object(() => transport.get(transport.uri('/api/v1/me/payment-config'))));

  @override
  Future<PaymentOptions> paymentOptions(String orderId) async =>
      PaymentOptions.fromJson(await _object(() => transport.get(transport.uri('/api/v1/me/orders/$orderId/payment-options'))));

  @override
  Future<PaymentIntent> chooseMethod(String orderId, String method, String idempotencyKey) async => PaymentIntent.fromJson(
      await _object(() => _post('/api/v1/me/orders/$orderId/payment-intents', {'method': method})..headers['Idempotency-Key'] = idempotencyKey));

  @override
  Future<PaymentIntent> claim(String intentId) async => PaymentIntent.fromJson(await _object(() => _post('/api/v1/me/payments/$intentId/claim')));

  @override
  Future<PaymentDetail> paymentDetail(String intentId) async =>
      PaymentDetail.fromJson(await _object(() => transport.get(transport.uri('/api/v1/me/payments/$intentId'))));

  @override
  Future<PaymentDetail> confirmReturn(String intentId, String returnId) async =>
      PaymentDetail.fromJson(await _object(() => _post('/api/v1/me/payments/$intentId/returns/$returnId/confirm')));

  @override
  Future<PaymentDetail> rejectReturn(String intentId, String returnId, String reason) async =>
      PaymentDetail.fromJson(await _object(() => _post('/api/v1/me/payments/$intentId/returns/$returnId/reject', {'reason': reason})));
}
