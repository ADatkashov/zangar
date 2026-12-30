import 'dart:convert';
import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../net/control_timeouts.dart';
part 'direct_finance_api.dart';

/// Control finance (slots 061-066) over `/api/v1/control/finance`. Amounts are integer tenge. Payouts are ledger accruals, not
/// bank transfers: the service stores no paid-out state. Refunds need an explicit reason and a client-generated UUID key (reuse
/// the same key when retrying the same submit; a new key for a new decision).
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

typedef FinanceSummary = ({
  int payments,
  int capturedTenge,
  int commissionTenge,
  int refundedTenge,
  Map<String, int> byStatus,
  int awaitingConfirmation,
});

typedef FinancePaymentPage = ({
  int total,
  FinanceSummary summary,
  List<FinancePayment> items,
});

typedef FinanceRefund = ({
  String eventId,
  String intentId,
  String orderNumber,
  String serviceTitle,
  String partnerName,
  int amountTenge,
  String? actorName,
  String? reason,
  DateTime createdAt,
});

typedef FinanceRefundPage = ({
  int total,
  int refundedTenge,
  List<FinanceRefund> items,
});

typedef FinanceLeg = ({String kind, int amountTenge, DateTime createdAt});

/// One provider/ledger event of a payment (payment.created, payment.succeeded, payment.refunded, ...).
typedef FinanceEvent = ({
  String type,
  DateTime createdAt,
  int? amountTenge,
  String? reason,
  String? actorRole,
});

typedef FinancePaymentDetail = ({
  FinancePayment payment,
  String clientSubject,
  int partnerPayableTenge,
  int platformCommissionTenge,
  int refundableTenge,
  List<FinanceLeg> settlement,
  List<FinanceRefund> refunds,
  List<FinanceEvent> timeline,
  List<PaymentReturn> returns,
});

typedef FinancePayout = ({
  String partnerId,
  String partnerName,
  int payableTenge,
  int clawbackTenge,
  int netTenge,
  int legs,
  DateTime? lastAt,
});

typedef FinancePayoutPage = ({
  int total,
  int payableTenge,
  int clawbackTenge,
  int netTenge,
  List<FinancePayout> items,
});

typedef FinancePayoutLeg = ({
  String id,
  String kind,
  int amountTenge,
  DateTime createdAt,
  String orderNumber,
});

typedef FinancePayoutDetail = ({
  FinancePayout partner,
  int legsTotal,
  List<FinancePayoutLeg> legs,
});

/// An exported CSV with the server's row count and truncation flag (capped at 20000 rows).
typedef FinanceExport = ({
  String filename,
  List<int> bytes,
  int rows,
  bool truncated,
});

abstract class FinanceApi implements DirectFinanceApi {
  Future<FinancePaymentPage> payments({
    String? status,
    String? provider,
    String? partnerId,
    String? mode,
    String? method,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  });

  Future<FinancePaymentDetail> payment(String intentId);

  Future<FinancePaymentDetail> refund(
    String intentId, {
    required String idempotencyKey,
    required String reason,
    int? amountTenge,
  });

  Future<FinanceRefundPage> refunds({
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  });

  Future<FinancePayoutPage> payouts({
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  });

  Future<FinancePayoutDetail> payout(
    String partnerId, {
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  });

  /// [kind] is payments, refunds or payouts.
  Future<FinanceExport> export(String kind, {DateTime? from, DateTime? to});
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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

FinanceRefund parseFinanceRefund(Map<String, dynamic> j) => (
  eventId: j['eventId'] as String,
  intentId: j['intentId'] as String,
  orderNumber: j['orderNumber'] as String,
  serviceTitle: j['serviceTitle'] as String,
  partnerName: j['partnerName'] as String,
  amountTenge: j['amountTenge'] as int,
  actorName: j['actorName'] as String?,
  reason: j['reason'] as String?,
  createdAt: DateTime.parse(j['createdAt'] as String),
);

FinancePayout parseFinancePayout(Map<String, dynamic> j) => (
  partnerId: j['partnerId'] as String,
  partnerName: j['partnerName'] as String,
  payableTenge: j['payableTenge'] as int,
  clawbackTenge: j['clawbackTenge'] as int,
  netTenge: j['netTenge'] as int,
  legs: j['legs'] as int,
  lastAt: j['lastAt'] == null ? null : DateTime.parse(j['lastAt'] as String),
);

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) => [
  for (final e in v! as List<dynamic>) f(e as Map<String, dynamic>),
];

FinancePaymentPage parseFinancePaymentPage(Map<String, dynamic> j) {
  final s = j['summary'] as Map<String, dynamic>;
  return (
    total: j['total'] as int,
    summary: (
      payments: s['payments'] as int,
      capturedTenge: s['capturedTenge'] as int,
      commissionTenge: s['commissionTenge'] as int,
      refundedTenge: s['refundedTenge'] as int,
      awaitingConfirmation: (s['awaitingConfirmation'] as int?) ?? 0,
      byStatus: {
        for (final b
            in (s['byStatus'] as List<dynamic>).cast<Map<String, dynamic>>())
          b['status'] as String: b['count'] as int,
      },
    ),
    items: _list(j['items'], parseFinancePayment),
  );
}

FinancePaymentDetail parseFinancePaymentDetail(Map<String, dynamic> j) => (
  payment: parseFinancePayment(j['payment'] as Map<String, dynamic>),
  clientSubject: j['clientSubject'] as String,
  partnerPayableTenge: j['partnerPayableTenge'] as int,
  platformCommissionTenge: j['platformCommissionTenge'] as int,
  refundableTenge: j['refundableTenge'] as int,
  settlement: _list(
    j['settlement'],
    (l) => (
      kind: l['kind'] as String,
      amountTenge: l['amountTenge'] as int,
      createdAt: DateTime.parse(l['createdAt'] as String),
    ),
  ),
  refunds: _list(j['refunds'], parseFinanceRefund),
  timeline: _list(
    j['timeline'] ?? const <dynamic>[],
    (e) => (
      type: e['type'] as String,
      createdAt: DateTime.parse(e['createdAt'] as String),
      amountTenge: e['amountTenge'] as int?,
      reason: e['reason'] as String?,
      actorRole: e['actorRole'] as String?,
    ),
  ),
  returns: _list(j['returns'] ?? const <dynamic>[], parsePaymentReturn),
);

class HttpFinanceApi with _DirectFinanceCalls implements FinanceApi {
  HttpFinanceApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.money,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Uri _uri(String path, Map<String, String?> query) =>
      Uri.parse('$baseUrl/api/v1/control/finance$path').replace(
        queryParameters: {
          for (final e in query.entries)
            if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
        },
      );

  @override
  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String?> query = const {},
    String? idempotencyKey,
    Map<String, Object?>? body,
  }) async {
    final json = await controlJson(send, timeout, () {
      final r = http.Request(method, _uri(path, query))
        ..headers['Accept'] = 'application/json';
      if (idempotencyKey != null) r.headers['Idempotency-Key'] = idempotencyKey;
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return json! as Map<String, dynamic>;
  }

  Map<String, String?> _period(
    DateTime? from,
    DateTime? to,
    int limit,
    int offset,
  ) => {
    'from': from == null ? null : _day(from),
    'to': to == null ? null : _day(to),
    'limit': '$limit',
    'offset': '$offset',
  };

  @override
  Future<FinancePaymentPage> payments({
    String? status,
    String? provider,
    String? partnerId,
    String? mode,
    String? method,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async => parseFinancePaymentPage(
    await _call(
      'GET',
      '/payments',
      query: {
        'status': status,
        'provider': provider,
        'partnerId': partnerId,
        'mode': mode,
        'method': method,
        'q': q.trim(),
        ..._period(from, to, limit, offset),
      },
    ),
  );

  @override
  Future<FinancePaymentDetail> payment(String intentId) async =>
      parseFinancePaymentDetail(
        await _call('GET', '/payments/${Uri.encodeComponent(intentId)}'),
      );

  @override
  Future<FinancePaymentDetail> refund(
    String intentId, {
    required String idempotencyKey,
    required String reason,
    int? amountTenge,
  }) async => parseFinancePaymentDetail(
    await _call(
      'POST',
      '/payments/${Uri.encodeComponent(intentId)}/refund',
      idempotencyKey: idempotencyKey,
      body: {'reason': reason.trim(), 'amountTenge': ?amountTenge},
    ),
  );

  @override
  Future<FinanceRefundPage> refunds({
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/refunds',
      query: {
        'partnerId': partnerId,
        'q': q.trim(),
        ..._period(from, to, limit, offset),
      },
    );
    return (
      total: j['total'] as int,
      refundedTenge: j['refundedTenge'] as int,
      items: _list(j['items'], parseFinanceRefund),
    );
  }

  @override
  Future<FinancePayoutPage> payouts({
    String q = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/payouts',
      query: {'q': q.trim(), ..._period(from, to, limit, offset)},
    );
    return (
      total: j['total'] as int,
      payableTenge: j['payableTenge'] as int,
      clawbackTenge: j['clawbackTenge'] as int,
      netTenge: j['netTenge'] as int,
      items: _list(j['items'], parseFinancePayout),
    );
  }

  @override
  Future<FinancePayoutDetail> payout(
    String partnerId, {
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/payouts/${Uri.encodeComponent(partnerId)}',
      query: _period(from, to, limit, offset),
    );
    return (
      partner: parseFinancePayout(j['partner'] as Map<String, dynamic>),
      legsTotal: j['legsTotal'] as int,
      legs: _list(
        j['legs'],
        (l) => (
          id: l['id'] as String,
          kind: l['kind'] as String,
          amountTenge: l['amountTenge'] as int,
          createdAt: DateTime.parse(l['createdAt'] as String),
          orderNumber: l['orderNumber'] as String,
        ),
      ),
    );
  }

  @override
  Future<FinanceExport> export(
    String kind, {
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await send(
      () => http.Request(
        'GET',
        _uri('/export', {
          'kind': kind,
          'from': from == null ? null : _day(from),
          'to': to == null ? null : _day(to),
        }),
      ),
    ).timeout(timeout);
    if (res.statusCode != 200) {
      var code = 'http_${res.statusCode}';
      String? cid;
      try {
        final p = jsonDecode(utf8.decode(res.bodyBytes));
        if (p is Map) {
          code = (p['code'] as String?) ?? code;
          cid = p['correlationId'] as String?;
        }
      } on FormatException {
        // not a problem body: keep the status-based code
      }
      throw ControlApiException(res.statusCode, code, cid);
    }
    final disposition = res.headers['content-disposition'] ?? '';
    final name = RegExp(r'filename="([^"]+)"')
        .firstMatch(disposition)
        ?.group(1);
    return (
      filename: name ?? '$kind.csv',
      bytes: res.bodyBytes,
      rows: int.tryParse(res.headers['x-report-rows'] ?? '') ?? 0,
      truncated: res.headers['x-report-truncated'] == 'true',
    );
  }
}
