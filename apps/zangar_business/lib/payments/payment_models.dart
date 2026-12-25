/// Wire models of the direct-payment contract (docs/payments/DIRECT_PAYMENT.md). Amounts are integer
/// tenge and always come from the server; a confirmation is a statement of a person, never a bank check.
library;

const paymentMethods = ['kaspi_qr', 'remote', 'cash', 'card_pos', 'other'];

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
List<Map<String, dynamic>> _maps(Object? v) => [for (final e in (v as List<dynamic>? ?? const [])) e as Map<String, dynamic>];

class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.status,
    required this.amountTenge,
    this.orderNumber,
    this.commissionTenge = 0,
    this.refundedTenge = 0,
    this.mode = 'direct',
    this.method,
    this.createdAt,
    this.claimedAt,
    this.confirmedAt,
    this.confirmedByRole,
    this.rejectedAt,
    this.rejectionReason,
    this.openReturns = 0,
  });

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: j['id'] as String,
    orderId: j['orderId'] as String,
    orderNumber: j['orderNumber'] as String?,
    status: j['status'] as String,
    amountTenge: _int(j['amountTenge']),
    commissionTenge: _int(j['commissionTenge']),
    refundedTenge: _int(j['refundedTenge']),
    mode: (j['mode'] as String?) ?? 'direct',
    method: j['method'] as String?,
    createdAt: _time(j['createdAt']),
    claimedAt: _time(j['claimedAt']),
    confirmedAt: _time(j['confirmedAt']),
    confirmedByRole: j['confirmedByRole'] as String?,
    rejectedAt: _time(j['rejectedAt']),
    rejectionReason: j['rejectionReason'] as String?,
    openReturns: _int(j['openReturns']),
  );

  final String id;
  final String orderId;
  final String? orderNumber;
  final String status;
  final int amountTenge;
  final int commissionTenge;
  final int refundedTenge;
  final String mode;
  final String? method;
  final DateTime? createdAt;
  final DateTime? claimedAt;
  final DateTime? confirmedAt;
  final String? confirmedByRole;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final int openReturns;

  bool get isDirect => mode != 'online';
  bool get awaitingConfirmation => status == 'processing';
  bool get received => status == 'succeeded' || status == 'refunded' || status == 'partially_refunded';
}

class PaymentReturn {
  const PaymentReturn({
    required this.id,
    required this.intentId,
    required this.amountTenge,
    required this.state,
    this.reason,
    this.method,
    this.closeNote,
    this.createdAt,
    this.sentAt,
    this.closedAt,
  });

  factory PaymentReturn.fromJson(Map<String, dynamic> j) => PaymentReturn(
    id: j['id'] as String,
    intentId: j['intentId'] as String,
    amountTenge: _int(j['amountTenge']),
    state: j['state'] as String,
    reason: j['reason'] as String?,
    method: j['method'] as String?,
    closeNote: j['closeNote'] as String?,
    createdAt: _time(j['createdAt']),
    sentAt: _time(j['sentAt']),
    closedAt: _time(j['closedAt']),
  );

  final String id;
  final String intentId;
  final int amountTenge;
  final String state;
  final String? reason;
  final String? method;
  final String? closeNote;
  final DateTime? createdAt;
  final DateTime? sentAt;
  final DateTime? closedAt;

  /// The business is asked (or asked again after the client said nothing arrived) to return the money.
  bool get awaitsSending => state == 'requested' || state == 'rejected';

  /// Still counts against what can be returned; a confirmed one is already in `refundedTenge`.
  bool get open => state != 'confirmed' && state != 'cancelled';
}

class PaymentHistoryEntry {
  const PaymentHistoryEntry({required this.type, this.at, this.actorRole, this.amountTenge, this.reason});

  factory PaymentHistoryEntry.fromJson(Map<String, dynamic> j) => PaymentHistoryEntry(
    type: j['type'] as String,
    at: _time(j['at']),
    actorRole: j['actorRole'] as String?,
    amountTenge: (j['amountTenge'] as num?)?.toInt(),
    reason: j['reason'] as String?,
  );

  final String type;
  final DateTime? at;
  final String? actorRole;
  final int? amountTenge;
  final String? reason;
}

class OrderPayment {
  const OrderPayment({
    required this.mode,
    required this.orderId,
    this.amountTenge,
    this.payable = false,
    this.canConfirm = false,
    this.methods = const [],
    this.payment,
    this.returns = const [],
    this.history = const [],
  });

  factory OrderPayment.fromJson(Map<String, dynamic> j) => OrderPayment(
    mode: (j['mode'] as String?) ?? 'direct',
    orderId: j['orderId'] as String,
    amountTenge: (j['amountTenge'] as num?)?.toInt(),
    payable: j['payable'] == true,
    canConfirm: j['canConfirm'] == true,
    methods: [for (final m in (j['methods'] as List<dynamic>? ?? const [])) m as String],
    payment: j['payment'] == null ? null : Payment.fromJson(j['payment'] as Map<String, dynamic>),
    returns: [for (final r in _maps(j['returns'])) PaymentReturn.fromJson(r)],
    history: [for (final h in _maps(j['history'])) PaymentHistoryEntry.fromJson(h)],
  );

  final String mode;
  final String orderId;
  final int? amountTenge;
  final bool payable;
  final bool canConfirm;
  final List<String> methods;
  final Payment? payment;
  final List<PaymentReturn> returns;
  final List<PaymentHistoryEntry> history;

  /// Still available for a new manual return.
  int get returnableTenge {
    final p = payment;
    if (p == null || !(p.status == 'succeeded' || p.status == 'partially_refunded')) return 0;
    final open = returns.where((r) => r.open).fold(0, (sum, r) => sum + r.amountTenge);
    final left = p.amountTenge - p.refundedTenge - open;
    return left > 0 ? left : 0;
  }
}

class PaymentListItem {
  const PaymentListItem({required this.payment, required this.serviceTitle, this.returns = const []});

  factory PaymentListItem.fromJson(Map<String, dynamic> j) => PaymentListItem(
    payment: Payment.fromJson(j['payment'] as Map<String, dynamic>),
    serviceTitle: (j['serviceTitle'] as String?) ?? '',
    returns: [for (final r in _maps(j['returns'])) PaymentReturn.fromJson(r)],
  );

  final Payment payment;
  final String serviceTitle;
  final List<PaymentReturn> returns;
}

class PaymentsPage {
  const PaymentsPage({
    required this.total,
    required this.awaitingConfirmation,
    required this.receivedTenge,
    required this.returnedTenge,
    required this.commissionTenge,
    required this.items,
  });

  factory PaymentsPage.fromJson(Map<String, dynamic> j) => PaymentsPage(
    total: _int(j['total']),
    awaitingConfirmation: _int(j['awaitingConfirmation']),
    receivedTenge: _int(j['receivedTenge']),
    returnedTenge: _int(j['returnedTenge']),
    commissionTenge: _int(j['commissionTenge']),
    items: [for (final i in _maps(j['items'])) PaymentListItem.fromJson(i)],
  );

  final int total;

  /// Number of payments waiting for the business's confirmation.
  final int awaitingConfirmation;
  final int receivedTenge;
  final int returnedTenge;
  final int commissionTenge;
  final List<PaymentListItem> items;
}

class PaymentMethodSetting {
  const PaymentMethodSetting({required this.kind, required this.enabled, this.instructions});
  final String kind;
  final bool enabled;
  final String? instructions;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'enabled': enabled,
    'instructions': (instructions == null || instructions!.trim().isEmpty) ? null : instructions!.trim(),
  };
}

class PaymentCollector {
  const PaymentCollector({required this.specialistId, required this.name, required this.linked, required this.canConfirm});
  final String specialistId;
  final String name;
  final bool linked;
  final bool canConfirm;
}

class PaymentSettings {
  const PaymentSettings({
    required this.mode,
    required this.commissionBps,
    required this.canEdit,
    required this.methods,
    required this.collectors,
  });

  factory PaymentSettings.fromJson(Map<String, dynamic> j) => PaymentSettings(
    mode: (j['mode'] as String?) ?? 'direct',
    commissionBps: _int(j['commissionBps']),
    canEdit: j['canEdit'] == true,
    methods: [
      for (final m in _maps(j['methods']))
        PaymentMethodSetting(kind: m['kind'] as String, enabled: m['enabled'] == true, instructions: m['instructions'] as String?),
    ],
    collectors: [
      for (final c in _maps(j['collectors']))
        PaymentCollector(
          specialistId: c['specialistId'] as String,
          name: (c['name'] as String?) ?? '',
          linked: c['linked'] == true,
          canConfirm: c['canConfirm'] == true,
        ),
    ],
  );

  final String mode;
  final int commissionBps;
  final bool canEdit;
  final List<PaymentMethodSetting> methods;
  final List<PaymentCollector> collectors;
}
