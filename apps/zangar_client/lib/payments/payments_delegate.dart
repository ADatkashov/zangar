import 'http_payments_api.dart';
import 'payments_api.dart';

/// Lets the HTTP backend expose [PaymentsApi] by forwarding to [HttpPaymentsApi].
mixin PaymentsDelegate implements PaymentsApi, PromoApi {
  HttpPaymentsApi get paymentsHttp;

  @override
  Future<PaymentIntent?> orderPayment(String orderId) => paymentsHttp.orderPayment(orderId);

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) => paymentsHttp.createIntent(orderId, idempotencyKey);

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) => paymentsHttp.confirm(intentId, methodId);

  @override
  Future<PaymentIntent> cancel(String intentId) => paymentsHttp.cancel(intentId);

  @override
  Future<List<PaymentIntent>> payments() => paymentsHttp.payments();

  @override
  Future<List<PaymentMethod>> methods() => paymentsHttp.methods();

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) => paymentsHttp.createMethod(brand, last4);

  @override
  Future<void> deleteMethod(String methodId) => paymentsHttp.deleteMethod(methodId);

  @override
  Future<void> applyPromo(String orderId, String code, String idempotencyKey) => paymentsHttp.applyPromo(orderId, code, idempotencyKey);

  @override
  Future<void> removePromo(String orderId) => paymentsHttp.removePromo(orderId);

  @override
  Future<PaymentConfig> paymentConfig() => paymentsHttp.paymentConfig();

  @override
  Future<PaymentOptions> paymentOptions(String orderId) => paymentsHttp.paymentOptions(orderId);

  @override
  Future<PaymentIntent> chooseMethod(String orderId, String method, String idempotencyKey) =>
      paymentsHttp.chooseMethod(orderId, method, idempotencyKey);

  @override
  Future<PaymentIntent> claim(String intentId) => paymentsHttp.claim(intentId);

  @override
  Future<PaymentDetail> paymentDetail(String intentId) => paymentsHttp.paymentDetail(intentId);

  @override
  Future<PaymentDetail> confirmReturn(String intentId, String returnId) => paymentsHttp.confirmReturn(intentId, returnId);

  @override
  Future<PaymentDetail> rejectReturn(String intentId, String returnId, String reason) =>
      paymentsHttp.rejectReturn(intentId, returnId, reason);
}
