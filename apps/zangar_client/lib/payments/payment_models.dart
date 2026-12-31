/// Wire models of docs/payments/DIRECT_PAYMENT.md. All amounts are integer tenge computed by the server.
library;

/// Ways of paying a business partner directly.
const paymentKinds = ['kaspi_qr', 'remote', 'cash', 'card_pos', 'other'];

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// A payment as the server reports it.
class PaymentIntent {
  const PaymentIntent({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.amountTenge,
    required this.refundedTenge,
    required this.provider,
    required this.currency,
    required this.createdAt,
    this.mode = 'direct',
    this.commissionTenge = 0,
    this.method,
    this.instructions,
    this.claimedAt,
    this.confirmedAt,
    this.confirmedByRole,
    this.rejectedAt,
    this.rejectionReason,
    this.partnerName,
    this.openReturns = 0,
    this.discountTenge = 0,
    this.promoCode,
  });

  final String id;
  final String orderId;
  final String orderNumber;
  final String status;
  final int amountTenge;
  final int refundedTenge;
  final String provider;
  final String currency;
  final String createdAt;

  /// `direct` or `online`; stored on the payment, so switching the platform mode never rewrites history.
  final String mode;
  final int commissionTenge;
  final String? method;

  /// The partner's own text; shown as plain text, never turned into links.
  final String? instructions;
  final String? claimedAt;
  final String? confirmedAt;
  final String? confirmedByRole;
  final String? rejectedAt;
  final String? rejectionReason;
  final String? partnerName;
  final int openReturns;

  /// Promo discount already taken off [amountTenge].
  final int discountTenge;
  final String? promoCode;

  bool get direct => mode != 'online';
  int get totalTenge => amountTenge;

  /// Money was confirmed as received (possibly returned afterwards).
  bool get paid => status == 'succeeded' || status == 'refunded' || status == 'partially_refunded';

  factory PaymentIntent.fromJson(Map<String, dynamic> j) => PaymentIntent(
        id: j['id'] as String,
        orderId: j['orderId'] as String,
        orderNumber: j['orderNumber'] as String,
        status: j['status'] as String,
        amountTenge: (j['amountTenge'] as num).toInt(),
        refundedTenge: _int(j['refundedTenge']),
        provider: j['provider'] as String,
        currency: j['currency'] as String,
        createdAt: j['createdAt'] as String,
        mode: j['mode'] as String? ?? 'direct',
        commissionTenge: _int(j['commissionTenge']),
        method: j['method'] as String?,
        instructions: j['instructions'] as String?,
        claimedAt: j['claimedAt'] as String?,
        confirmedAt: j['confirmedAt'] as String?,
        confirmedByRole: j['confirmedByRole'] as String?,
        rejectedAt: j['rejectedAt'] as String?,
        rejectionReason: j['rejectionReason'] as String?,
        partnerName: j['partnerName'] as String?,
        openReturns: _int(j['openReturns']),
        discountTenge: _int(j['discountTenge']),
        promoCode: j['promoCode'] as String?,
      );
}

/// `GET /me/payment-config`. [direct] is the fail-safe default when it cannot be read.
class PaymentConfig {
  const PaymentConfig({required this.mode, required this.savedMethodsSupported});

  static const direct = PaymentConfig(mode: 'direct', savedMethodsSupported: false);

  final String mode;
  final bool savedMethodsSupported;

  bool get online => mode == 'online';

  /// Saved cards, wallets and their menu rows exist only when the server says so.
  bool get savedCards => online && savedMethodsSupported;

  factory PaymentConfig.fromJson(Map<String, dynamic> j) =>
      PaymentConfig(mode: j['mode'] == 'online' ? 'online' : 'direct', savedMethodsSupported: j['savedMethodsSupported'] == true);
}

class PaymentMethodOption {
  const PaymentMethodOption({required this.kind, this.instructions});
  final String kind;
  final String? instructions;
}

/// `GET /me/orders/{id}/payment-options`.
class PaymentOptions {
  const PaymentOptions({
    required this.mode,
    required this.orderId,
    required this.amountTenge,
    required this.currency,
    required this.payable,
    required this.blockedReason,
    required this.partnerName,
    required this.methods,
    this.grossTenge,
    this.discountTenge = 0,
    this.promoCode,
    this.promoCodes = false,
  });

  final String mode;
  final String orderId;
  final int? amountTenge;
  final String currency;
  final bool payable;

  /// `completion_not_confirmed`, `no_amount`, `already_paid` or null.
  final String? blockedReason;
  final String? partnerName;
  final List<PaymentMethodOption> methods;

  /// The agreed price before the promo discount; [amountTenge] is what is left to pay.
  final int? grossTenge;
  final int discountTenge;
  final String? promoCode;

  /// A code can be entered or removed for this order.
  final bool promoCodes;

  factory PaymentOptions.fromJson(Map<String, dynamic> j) => PaymentOptions(
        mode: j['mode'] as String? ?? 'direct',
        orderId: j['orderId'] as String,
        amountTenge: (j['amountTenge'] as num?)?.toInt(),
        currency: j['currency'] as String? ?? 'KZT',
        payable: j['payable'] == true,
        blockedReason: j['blockedReason'] as String?,
        partnerName: j['partnerName'] as String?,
        methods: [
          for (final m in (j['methods'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>())
            PaymentMethodOption(kind: m['kind'] as String, instructions: m['instructions'] as String?),
        ],
        grossTenge: (j['grossTenge'] as num?)?.toInt(),
        discountTenge: _int(j['discountTenge']),
        promoCode: j['promoCode'] as String?,
        promoCodes: j['promoCodes'] == true,
      );
}

/// A manual return of money, made outside ZANGAR.
class PaymentReturn {
  const PaymentReturn({
    required this.id,
    required this.amountTenge,
    required this.reason,
    required this.state,
    this.method,
    this.createdAt,
    this.sentAt,
    this.closedAt,
    this.closedByRole,
    this.closeNote,
  });

  final String id;
  final int amountTenge;
  final String reason;

  /// `requested`, `sent`, `confirmed`, `rejected` or `cancelled`.
  final String state;
  final String? method;
  final String? createdAt;
  final String? sentAt;
  final String? closedAt;
  final String? closedByRole;
  final String? closeNote;

  factory PaymentReturn.fromJson(Map<String, dynamic> j) => PaymentReturn(
        id: j['id'] as String,
        amountTenge: _int(j['amountTenge']),
        reason: j['reason'] as String? ?? '',
        state: j['state'] as String,
        method: j['method'] as String?,
        createdAt: j['createdAt'] as String?,
        sentAt: j['sentAt'] as String?,
        closedAt: j['closedAt'] as String?,
        closedByRole: j['closedByRole'] as String?,
        closeNote: j['closeNote'] as String?,
      );
}

class PaymentHistoryEntry {
  const PaymentHistoryEntry({required this.type, required this.at, this.actorRole, this.amountTenge, this.reason});
  final String type;
  final String at;
  final String? actorRole;
  final int? amountTenge;
  final String? reason;

  factory PaymentHistoryEntry.fromJson(Map<String, dynamic> j) => PaymentHistoryEntry(
        type: j['type'] as String,
        at: j['at'] as String,
        actorRole: j['actorRole'] as String?,
        amountTenge: (j['amountTenge'] as num?)?.toInt(),
        reason: j['reason'] as String?,
      );
}

/// `GET /me/payments/{intentId}`.
class PaymentDetail {
  const PaymentDetail({required this.payment, this.history = const [], this.returns = const []});
  final PaymentIntent payment;
  final List<PaymentHistoryEntry> history;
  final List<PaymentReturn> returns;

  factory PaymentDetail.fromJson(Map<String, dynamic> j) => PaymentDetail(
        payment: PaymentIntent.fromJson(j['payment'] as Map<String, dynamic>),
        history: [for (final e in (j['history'] as List<dynamic>? ?? const [])) PaymentHistoryEntry.fromJson(e as Map<String, dynamic>)],
        returns: [for (final r in (j['returns'] as List<dynamic>? ?? const [])) PaymentReturn.fromJson(r as Map<String, dynamic>)],
      );
}
