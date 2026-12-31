part of 'finance_api.dart';

/// One payment as the Control finance screens list it.
typedef FinancePayment = ({
  String intentId,
  String orderId,
  String orderNumber,
  String serviceTitle,
  String partnerId,
  String partnerName,
  String status,
  String provider,
  int amountTenge,
  int commissionTenge,
  int refundedTenge,
  String currency,
  DateTime createdAt,
  /// `direct` (the client pays the business; nothing passes through ZANGAR) or `online`. Stored per payment.
  String mode,
  String? method,
  /// `business` or `specialist`: a person's statement, never a bank verification.
  String? confirmedByRole,
  DateTime? confirmedAt,
  int openReturns,

  /// Company-funded promo discount already taken off [amountTenge].
  int discountTenge,
  String? promoCode,
});

FinancePayment parseFinancePayment(Map<String, dynamic> j) => (
  intentId: j['intentId'] as String,
  orderId: j['orderId'] as String,
  orderNumber: j['orderNumber'] as String,
  serviceTitle: j['serviceTitle'] as String,
  partnerId: j['partnerId'] as String,
  partnerName: j['partnerName'] as String,
  status: j['status'] as String,
  provider: j['provider'] as String,
  amountTenge: j['amountTenge'] as int,
  commissionTenge: j['commissionTenge'] as int,
  refundedTenge: j['refundedTenge'] as int,
  currency: j['currency'] as String,
  createdAt: DateTime.parse(j['createdAt'] as String),
  // Older servers have no modes: everything they recorded went through the provider.
  mode: (j['mode'] as String?) ?? 'online',
  method: j['method'] as String?,
  confirmedByRole: j['confirmedByRole'] as String?,
  confirmedAt: _time(j['confirmedAt']),
  openReturns: (j['openReturns'] as int?) ?? 0,
  discountTenge: (j['discountTenge'] as int?) ?? 0,
  promoCode: j['promoCode'] as String?,
);
