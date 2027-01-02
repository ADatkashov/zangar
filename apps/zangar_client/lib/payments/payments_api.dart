import '../booking/models.dart';
import 'payment_models.dart';

export 'payment_models.dart';

/// A saved payment method (mock entries in DEV/TEST; real PSP tokens later).
class PaymentMethod {
  const PaymentMethod({required this.id, required this.provider, required this.brand, required this.last4, required this.isDefault});

  final String id;
  final String provider;
  final String brand;
  final String last4;
  final bool isDefault;

  factory PaymentMethod.fromJson(Map<String, dynamic> j) => PaymentMethod(
        id: j['id'] as String,
        provider: j['provider'] as String,
        brand: j['brand'] as String,
        last4: j['last4'] as String,
        isDefault: j['isDefault'] as bool,
      );
}

/// The app-side payment seam. Screens depend only on this; the real PSP adapter
/// replaces the implementation later without touching the screens.
abstract interface class PaymentsApi {
  /// Latest intent for an order, or null when none exists yet.
  Future<PaymentIntent?> orderPayment(String orderId);

  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey);

  Future<PaymentIntent> confirm(String intentId, String? methodId);

  Future<PaymentIntent> cancel(String intentId);

  Future<List<PaymentIntent>> payments();

  Future<List<PaymentMethod>> methods();

  Future<PaymentMethod> createMethod(String brand, String last4);

  Future<void> deleteMethod(String methodId);

  // ---- direct mode (docs/payments/DIRECT_PAYMENT.md) ----

  Future<PaymentConfig> paymentConfig();

  Future<PaymentOptions> paymentOptions(String orderId);

  /// Records the chosen way of paying the partner; on a `created` payment a different method changes it.
  Future<PaymentIntent> chooseMethod(String orderId, String method, String idempotencyKey);

  /// The client says "I paid". The payment is only paid once the business confirms it.
  Future<PaymentIntent> claim(String intentId);

  Future<PaymentDetail> paymentDetail(String intentId);

  Future<PaymentDetail> confirmReturn(String intentId, String returnId);

  Future<PaymentDetail> rejectReturn(String intentId, String returnId, String reason);
}

/// Promo code of one order. The discount and what is left to pay are always the server's answer.
abstract interface class PromoApi {
  Future<void> applyPromo(String orderId, String code, String idempotencyKey);

  Future<void> removePromo(String orderId);
}

/// Honest fallback when no payments backend is wired in this environment.
class NotConnectedPaymentsApi implements PaymentsApi {
  const NotConnectedPaymentsApi();

  static const _e = ContractUnavailable('no payments API in this environment');

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async => throw _e;

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async => throw _e;

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async => throw _e;

  @override
  Future<PaymentIntent> cancel(String intentId) async => throw _e;

  @override
  Future<List<PaymentIntent>> payments() async => throw _e;

  @override
  Future<List<PaymentMethod>> methods() async => throw _e;

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async => throw _e;

  @override
  Future<void> deleteMethod(String methodId) async => throw _e;

  @override
  Future<PaymentConfig> paymentConfig() async => throw _e;

  @override
  Future<PaymentOptions> paymentOptions(String orderId) async => throw _e;

  @override
  Future<PaymentIntent> chooseMethod(String orderId, String method, String idempotencyKey) async => throw _e;

  @override
  Future<PaymentIntent> claim(String intentId) async => throw _e;

  @override
  Future<PaymentDetail> paymentDetail(String intentId) async => throw _e;

  @override
  Future<PaymentDetail> confirmReturn(String intentId, String returnId) async => throw _e;

  @override
  Future<PaymentDetail> rejectReturn(String intentId, String returnId, String reason) async => throw _e;
}
