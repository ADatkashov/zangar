part of 'finance_api.dart';

/// A manual return of a direct payment: money goes back outside ZANGAR.
/// `requested` -> `sent` -> `confirmed`; `rejected` by the client, `cancelled` by Control.
typedef PaymentReturn = ({
  String id,
  String intentId,
  String orderId,
  String orderNumber,
  int amountTenge,
  String reason,
  String state,
  String? method,
  String requestedByRole,
  DateTime createdAt,
  DateTime? sentAt,
  DateTime? closedAt,
  String? closedByRole,
  String? closeNote,
  String? disputeId,
  String? partnerName,
  String? serviceTitle,
  String? requestedByName,
});

/// [totalAmountTenge] sums everything the filter matches; null from a server that has neither the sum nor the period filter.
typedef PaymentReturnPage = ({int total, int? totalAmountTenge, List<PaymentReturn> items});

/// Platform payment mode, read only: it is switched by server configuration with the owner's approval.
typedef PaymentModeInfo = ({String mode, String? provider, int commissionBps, bool onlineReady, List<String> blockers});

typedef Reconciliation = ({
  int awaitingCount,
  int awaitingTenge,
  DateTime? awaitingOldestAt,
  int unpaidCompleted,
  int receivedCount,
  int receivedTenge,
  int receivedByBusiness,
  int receivedBySpecialist,
  int rejectedCount,
  int returnsRequestedCount,
  int returnsRequestedTenge,
  int returnsSentCount,
  int returnsSentTenge,
});

DateTime? _time(Object? v) => v == null ? null : DateTime.parse(v as String);

PaymentReturn parsePaymentReturn(Map<String, dynamic> j) => (
  id: j['id'] as String,
  intentId: j['intentId'] as String,
  orderId: j['orderId'] as String,
  orderNumber: j['orderNumber'] as String,
  amountTenge: j['amountTenge'] as int,
  reason: (j['reason'] as String?) ?? '',
  state: j['state'] as String,
  method: j['method'] as String?,
  requestedByRole: j['requestedByRole'] as String,
  createdAt: DateTime.parse(j['createdAt'] as String),
  sentAt: _time(j['sentAt']),
  closedAt: _time(j['closedAt']),
  closedByRole: j['closedByRole'] as String?,
  closeNote: j['closeNote'] as String?,
  disputeId: j['disputeId'] as String?,
  partnerName: j['partnerName'] as String?,
  serviceTitle: j['serviceTitle'] as String?,
  requestedByName: j['requestedByName'] as String?,
);

PaymentModeInfo parsePaymentModeInfo(Map<String, dynamic> j) => (
  mode: j['mode'] as String,
  provider: j['provider'] as String?,
  commissionBps: j['commissionBps'] as int,
  onlineReady: j['onlineReady'] as bool,
  blockers: [for (final b in j['blockers'] as List<dynamic>) b as String],
);

Reconciliation parseReconciliation(Map<String, dynamic> j) {
  Map<String, dynamic> m(String k) => j[k] as Map<String, dynamic>;
  final awaiting = m('awaitingConfirmation');
  final received = m('received');
  return (
    awaitingCount: awaiting['count'] as int,
    awaitingTenge: awaiting['amountTenge'] as int,
    awaitingOldestAt: _time(awaiting['oldestAt']),
    unpaidCompleted: m('unpaidCompleted')['count'] as int,
    receivedCount: received['count'] as int,
    receivedTenge: received['amountTenge'] as int,
    receivedByBusiness: received['byBusiness'] as int,
    receivedBySpecialist: received['bySpecialist'] as int,
    rejectedCount: m('rejected')['count'] as int,
    returnsRequestedCount: m('returnsRequested')['count'] as int,
    returnsRequestedTenge: m('returnsRequested')['amountTenge'] as int,
    returnsSentCount: m('returnsSent')['count'] as int,
    returnsSentTenge: m('returnsSent')['amountTenge'] as int,
  );
}

/// The direct-payment part of the Control finance contract.
abstract class DirectFinanceApi {
  Future<PaymentModeInfo> paymentMode();

  Future<Reconciliation> reconciliation();

  /// [from] (inclusive) and [to] (exclusive) bound the creation time.
  Future<PaymentReturnPage> paymentReturns({String? state, DateTime? from, DateTime? to, int limit = 20, int offset = 0});

  /// Operator closes a sent return as received; [reason] is mandatory.
  Future<FinancePaymentDetail> confirmReturn(String returnId, {required String reason});

  /// Control withdraws a return request; [reason] is mandatory.
  Future<FinancePaymentDetail> cancelReturn(String returnId, {required String reason});
}

mixin _DirectFinanceCalls implements DirectFinanceApi {
  Future<Map<String, dynamic>> _call(String method, String path, {Map<String, String?> query = const {}, Map<String, Object?>? body});

  @override
  Future<PaymentModeInfo> paymentMode() async => parsePaymentModeInfo(await _call('GET', '/payment-mode'));

  @override
  Future<Reconciliation> reconciliation() async => parseReconciliation(await _call('GET', '/reconciliation'));

  @override
  Future<PaymentReturnPage> paymentReturns({String? state, DateTime? from, DateTime? to, int limit = 20, int offset = 0}) async {
    final j = await _call(
      'GET',
      '/payment-returns',
      query: {'state': state, 'from': from?.toUtc().toIso8601String(), 'to': to?.toUtc().toIso8601String(), 'limit': '$limit', 'offset': '$offset'},
    );
    return (total: j['total'] as int, totalAmountTenge: j['totalAmountTenge'] as int?, items: _list(j['items'], parsePaymentReturn));
  }

  Future<FinancePaymentDetail> _closeReturn(String returnId, String action, String reason) async =>
      parseFinancePaymentDetail(await _call('POST', '/payment-returns/${Uri.encodeComponent(returnId)}/$action', body: {'reason': reason.trim()}));

  @override
  Future<FinancePaymentDetail> confirmReturn(String returnId, {required String reason}) => _closeReturn(returnId, 'confirm', reason);

  @override
  Future<FinancePaymentDetail> cancelReturn(String returnId, {required String reason}) => _closeReturn(returnId, 'cancel', reason);
}
