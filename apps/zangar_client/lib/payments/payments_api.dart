import '../booking/models.dart';

/// A payment intent as the server reports it (amount computed server-side, integer tenge).
class PaymentIntent {
  const PaymentIntent({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.amountTenge,
    required this.commissionTenge,
    required this.refundedTenge,
    required this.provider,
    required this.currency,
    required this.createdAt,
  });

  final String id;
  final String orderId;
  final String orderNumber;
  final String status;
  final int amountTenge;
  final int commissionTenge;
  final int refundedTenge;
  final String provider;
  final String currency;
  final String createdAt;

  int get totalTenge => amountTenge + commissionTenge;

  factory PaymentIntent.fromJson(Map<String, dynamic> j) => PaymentIntent(
        id: j['id'] as String,
        orderId: j['orderId'] as String,
        orderNumber: j['orderNumber'] as String,
        status: j['status'] as String,
        amountTenge: (j['amountTenge'] as num).toInt(),
        commissionTenge: (j['commissionTenge'] as num).toInt(),
        refundedTenge: (j['refundedTenge'] as num).toInt(),
        provider: j['provider'] as String,
        currency: j['currency'] as String,
        createdAt: j['createdAt'] as String,
      );
}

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
}
