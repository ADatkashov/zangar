import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import 'payments_api.dart';

class HttpPaymentsApi implements PaymentsApi {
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
}
