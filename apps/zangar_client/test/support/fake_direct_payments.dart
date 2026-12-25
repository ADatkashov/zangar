import 'package:zangar_client/payments/payments_api.dart';

/// Direct-mode calls of [PaymentsApi] for fakes of the `online` screens: the server says `online`.
mixin OnlineModePayments implements PaymentsApi {
  @override
  Future<PaymentConfig> paymentConfig() async => const PaymentConfig(mode: 'online', savedMethodsSupported: true);

  @override
  Future<PaymentOptions> paymentOptions(String orderId) async => throw StateError('direct mode only');

  @override
  Future<PaymentIntent> chooseMethod(String orderId, String method, String idempotencyKey) async => throw StateError('direct mode only');

  @override
  Future<PaymentIntent> claim(String intentId) async => throw StateError('direct mode only');

  @override
  Future<PaymentDetail> paymentDetail(String intentId) async => throw StateError('direct mode only');

  @override
  Future<PaymentDetail> confirmReturn(String intentId, String returnId) async => throw StateError('direct mode only');

  @override
  Future<PaymentDetail> rejectReturn(String intentId, String returnId, String reason) async => throw StateError('direct mode only');
}
