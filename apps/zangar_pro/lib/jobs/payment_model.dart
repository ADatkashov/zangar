/// Direct payment of an order as the specialist sees it (docs/payments/DIRECT_PAYMENT.md, `OrderPayment`).
/// ZANGAR takes no money: every status is a statement by a person, never a bank verification.
/// Commission and other partner economics are deliberately not read from the wire.
library;

import 'package:zangar_design/zangar_design.dart';

enum PaymentMethod {
  kaspiQr('kaspi_qr'),
  remote('remote'),
  cash('cash'),
  cardPos('card_pos'),
  other('other');

  const PaymentMethod(this.wire);
  final String wire;

  /// A method this build does not know is shown as «other», never dropped.
  static PaymentMethod? fromWire(Object? value) => value == null
      ? null
      : values.firstWhere((m) => m.wire == value, orElse: () => other);
}

enum PaymentStatus {
  created,
  processing,
  succeeded,
  failed,
  cancelled,
  refunded,
  partiallyRefunded,
  unknown;

  static PaymentStatus fromWire(Object? value) => switch (value) {
    'created' => created,
    'processing' => processing,
    'succeeded' => succeeded,
    'failed' => failed,
    'cancelled' => cancelled,
    'refunded' => refunded,
    'partially_refunded' => partiallyRefunded,
    _ => unknown,
  };
}

class Payment {
  const Payment({
    required this.status,
    required this.amountTenge,
    this.method,
    this.mode = 'direct',
    this.refundedTenge = 0,
    this.openReturns = 0,
    this.partnerName,
    this.confirmedAt,
    this.confirmedByRole,
    this.rejectionReason,
  });

  final PaymentStatus status;
  final int amountTenge;
  final PaymentMethod? method;

  /// Mode stored on the payment itself; it never changes when the platform switches modes.
  final String mode;
  final int refundedTenge;
  final int openReturns;
  final String? partnerName;

  /// Instant of the confirmation (UTC), null before it.
  final DateTime? confirmedAt;

  /// `business` or `specialist`.
  final String? confirmedByRole;
  final String? rejectionReason;

  static Payment fromJson(Map<String, dynamic> j) => Payment(
    status: PaymentStatus.fromWire(j['status']),
    amountTenge: (j['amountTenge'] as num).toInt(),
    method: PaymentMethod.fromWire(j['method']),
    mode: j['mode'] as String? ?? 'direct',
    refundedTenge: (j['refundedTenge'] as num?)?.toInt() ?? 0,
    openReturns: (j['openReturns'] as num?)?.toInt() ?? 0,
    partnerName: j['partnerName'] as String?,
    confirmedAt: CityTime.tryParse(j['confirmedAt'] as String?),
    confirmedByRole: j['confirmedByRole'] as String?,
    rejectionReason: j['rejectionReason'] as String?,
  );
}

class OrderPayment {
  const OrderPayment({
    this.mode = 'direct',
    this.amountTenge,
    this.payable = false,
    this.canConfirm = false,
    this.methods = const [],
    this.payment,
    this.discountTenge = 0,
    this.promoCode,
  });

  final String mode;

  /// Company-funded promo discount already taken off [amountTenge]: collect [amountTenge], not the price.
  final int discountTenge;
  final String? promoCode;

  /// Server-computed; null while the order has no final amount.
  final int? amountTenge;
  final bool payable;

  /// The business owner granted this specialist the right to confirm money receipt.
  final bool canConfirm;

  /// Methods the partner accepts.
  final List<PaymentMethod> methods;
  final Payment? payment;

  /// A live or paid payment keeps the mode stored on it; a closed attempt leaves the platform mode.
  bool get direct => switch (payment?.status) {
    null || PaymentStatus.failed || PaymentStatus.cancelled => mode == 'direct',
    _ => payment!.mode == 'direct',
  };

  bool get paid => switch (payment?.status) {
    PaymentStatus.succeeded || PaymentStatus.refunded || PaymentStatus.partiallyRefunded => true,
    _ => false,
  };

  /// `canConfirm` is the server's whole answer (grant, not one's own order, an open or startable direct
  /// payment); the app adds no rule of its own, only what it needs to build the request.
  bool get confirmable => canConfirm && amountTenge != null && !paid && (methods.isNotEmpty || payment?.method != null);

  static OrderPayment fromJson(Map<String, dynamic> j) => OrderPayment(
    mode: j['mode'] as String? ?? 'direct',
    amountTenge: (j['amountTenge'] as num?)?.toInt(),
    payable: j['payable'] as bool? ?? false,
    canConfirm: j['canConfirm'] as bool? ?? false,
    methods: [
      for (final m in (j['methods'] as List<dynamic>?) ?? const [])
        PaymentMethod.fromWire(m)!,
    ],
    payment: j['payment'] == null
        ? null
        : Payment.fromJson(j['payment'] as Map<String, dynamic>),
    discountTenge: (j['discountTenge'] as num?)?.toInt() ?? 0,
    promoCode: j['promoCode'] as String?,
  );
}
