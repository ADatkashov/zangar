part of 'orders_api.dart';

/// One payment intent in Control's finance list (slot 061). No consumer identity.
class ControlPayment {
  const ControlPayment({
    required this.intentId,
    required this.orderId,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.partnerName = '',
    required this.status,
    required this.provider,
    required this.amountTenge,
    required this.commissionTenge,
    required this.refundedTenge,
    this.currency = 'KZT',
    this.createdAt,
    this.mode = 'online',
    this.method,
  });
  final String mode;
  final String? method;
  final String intentId;
  final String orderId;
  final String orderNumber;
  final String serviceTitle;
  final String partnerName;
  final String status;
  final String provider;
  final int amountTenge;
  final int commissionTenge;
  final int refundedTenge;
  final String currency;
  final DateTime? createdAt;

  bool get hasRefund => refundedTenge > 0;
}

Future<Map<String,int>> readTotals(ControlOrdersApi api) async {
  if (api is! LedgerApi) return const {};
  try {
    return await (api as LedgerApi).ledgerTotals();
  } catch (_) {
    // Older deployments may lack totals. Never substitute a partial page sum.
    return const {};
  }
}
