import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart';

import 'models.dart';
import 'disputes_api.dart';
import '../order_actions/order_actions_api.dart';
import '../order_actions/order_chat_api.dart';
import '../orders/orders_api.dart';
import '../net/control_timeouts.dart';

/// Control disputes 067-073 over `/api/v1/control/dispute-cases`: paged queue and history, the card with evidence and the
/// decision with an optional refund. The decision needs a client-generated UUID key (reuse it when retrying the same submit).
typedef DisputeCaseRow = ({
  String id,
  String bookingId,
  String orderNumber,
  String serviceTitle,
  String partnerName,
  String? specialistName,
  String reason,
  String status,
  String descriptionPreview,
  DateTime createdAt,
  DateTime? resolvedAt,
  int ageHours,
  int messages,
  int photos,
  String? priceType,
  int? priceFrom,
  String? currency,
});

typedef DisputeCaseCounts = ({
  int open,
  int resolved,
  int rejected,
  int cancelled,
});

typedef DisputeCasePage = ({
  int total,
  DisputeCaseCounts counts,
  List<DisputeCaseRow> items,
});

typedef DisputeEvidence = ({
  String photoId,
  String messageId,
  String authorRole,
  String contentType,
  int sizeBytes,
  DateTime createdAt,
});

typedef DisputePayment = ({
  String intentId,
  String status,
  int amountTenge,
  int refundedTenge,
  int refundableTenge,
  String currency,
  String? mode,
});

typedef DisputeCaseDetail = ({
  String id,
  String bookingId,
  String orderNumber,
  String serviceTitle,
  String partnerName,
  String? specialistName,
  String clientSubject,
  String reason,
  String description,
  String status,
  String? resolution,
  String? resolvedByName,
  DateTime createdAt,
  DateTime? resolvedAt,
  String orderStatus,
  String? priceType,
  int? priceFrom,
  String? currency,
  DateTime? slot,
  DisputePayment? payment,
  int messages,
  List<DisputeEvidence> evidence,
  int clientDisputes,
  int partnerDisputes,

  /// Who opened the dispute: consumer or business.
  String openedBy,
});

typedef DisputeDecisionResult = ({
  DisputeCaseDetail dispute,
  int refundedTenge,

  /// Direct payment: the decision only asks the business to return this much; nothing is refunded yet.
  int returnRequestedTenge,
  bool replayed,
});

abstract class DisputeCasesApi {
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  });

  /// The queue under the same filters as server CSV (audited, without client identity).
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to});

  Future<DisputeCaseDetail> detail(String id);

  /// [outcome] is resolved or rejected; [refundTenge] only with resolved. A dispute upheld on an order in progress
  /// ends the order instead: [orderAction] complete (with [amountTenge], the whole order amount) or cancel.
  Future<DisputeDecisionResult> decide(
    String id, {
    required String idempotencyKey,
    required String outcome,
    required String resolution,
    int? refundTenge,
    String? orderAction,
    int? amountTenge,
  });
}

/// What the order behind a dispute adds to its card: the proposed amounts and the chat of its parties.
abstract interface class DisputeOrderSources {
  Future<List<ControlEstimate>> estimates(String bookingId);

  /// Every read is audited by the server: call it only on the operator's request.
  OrderChatReviewApi get orderChat;
}

DateTime? _optTime(Object? v) => v == null ? null : DateTime.parse(v as String);

DisputeCaseRow parseDisputeCaseRow(Map<String, dynamic> j) => (
  id: j['id'] as String,
  bookingId: j['bookingId'] as String,
  orderNumber: j['orderNumber'] as String,
  serviceTitle: j['serviceTitle'] as String,
  partnerName: j['partnerName'] as String,
  specialistName: j['specialistName'] as String?,
  reason: j['reason'] as String,
  status: j['status'] as String,
  descriptionPreview: j['descriptionPreview'] as String,
  createdAt: DateTime.parse(j['createdAt'] as String),
  resolvedAt: _optTime(j['resolvedAt']),
  ageHours: j['ageHours'] as int,
  messages: j['messages'] as int,
  photos: j['photos'] as int,
  priceType: j['priceType'] as String?,
  priceFrom: j['priceFrom'] as int?,
  currency: j['currency'] as String?,
);

DisputeCaseDetail parseDisputeCaseDetail(Map<String, dynamic> j) {
  final p = j['payment'] as Map<String, dynamic>?;
  return (
    id: j['id'] as String,
    bookingId: j['bookingId'] as String,
    orderNumber: j['orderNumber'] as String,
    serviceTitle: j['serviceTitle'] as String,
    partnerName: j['partnerName'] as String,
    specialistName: j['specialistName'] as String?,
    clientSubject: j['clientSubject'] as String,
    reason: j['reason'] as String,
    description: j['description'] as String,
    status: j['status'] as String,
    resolution: j['resolution'] as String?,
    resolvedByName: j['resolvedByName'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String),
    resolvedAt: _optTime(j['resolvedAt']),
    orderStatus: j['orderStatus'] as String,
    priceType: j['priceType'] as String?,
    priceFrom: j['priceFrom'] as int?,
    currency: j['currency'] as String?,
    slot: CityTime.tryParse(j['slot'] as String?),
    payment: p == null
        ? null
        : (
            intentId: p['intentId'] as String,
            status: p['status'] as String,
            amountTenge: p['amountTenge'] as int,
            refundedTenge: p['refundedTenge'] as int,
            refundableTenge: p['refundableTenge'] as int,
            currency: p['currency'] as String,
            mode: p['mode'] as String?,
          ),
    messages: j['messages'] as int,
    evidence: [
      for (final e
          in (j['evidence'] as List<dynamic>).cast<Map<String, dynamic>>())
        (
          photoId: e['photoId'] as String,
          messageId: e['messageId'] as String,
          authorRole: e['authorRole'] as String,
          contentType: e['contentType'] as String,
          sizeBytes: (e['sizeBytes'] as int?) ?? 0,
          createdAt: DateTime.parse(e['createdAt'] as String),
        ),
    ],
    clientDisputes: j['clientDisputes'] as int,
    partnerDisputes: j['partnerDisputes'] as int,
    openedBy: j['openedBy'] as String? ?? 'consumer',
  );
}

class HttpDisputeCasesApi implements DisputeCasesApi, DisputeOrderSources {
  HttpDisputeCasesApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.money,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<List<ControlEstimate>> estimates(String bookingId) =>
      HttpControlOrdersApi(baseUrl: baseUrl, send: send).estimates(bookingId);

  @override
  OrderChatReviewApi get orderChat => HttpOrderActionsApi(baseUrl: baseUrl, send: send);

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String?> query = const {},
    String? idempotencyKey,
    Map<String, Object?>? body,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/dispute-cases$path').replace(
      queryParameters: {
        for (final e in query.entries)
          if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
      },
    );
    final json = await controlJson(send, timeout, () {
      final r = http.Request(method, uri)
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

  @override
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to}) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/dispute-cases/export').replace(
      queryParameters: {
        'status': ?status,
        'reason': ?reason,
        if (q.isNotEmpty) 'q': q,
        if (from != null) 'from': _day(from),
        if (to != null) 'to': _day(to),
      },
    );
    final res = await send(() => http.Request('GET', uri)).timeout(timeout);
    if (res.statusCode != 200) throw ControlApiException(res.statusCode, 'http_${res.statusCode}');
    return utf8.decode(res.bodyBytes);
  }

  @override
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '',
      query: {
        'status': status,
        'reason': reason,
        'partnerId': partnerId,
        'q': q.trim(),
        'from': from == null ? null : _day(from),
        'to': to == null ? null : _day(to),
        'sort': oldestFirst ? 'oldest' : 'newest',
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final c = j['counts'] as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      counts: (
        open: c['open'] as int,
        resolved: c['resolved'] as int,
        rejected: c['rejected'] as int,
        cancelled: c['cancelled'] as int,
      ),
      items: [
        for (final i
            in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          parseDisputeCaseRow(i),
      ],
    );
  }

  @override
  Future<DisputeCaseDetail> detail(String id) async =>
      parseDisputeCaseDetail(await _call('GET', '/${Uri.encodeComponent(id)}'));

  @override
  Future<DisputeDecisionResult> decide(
    String id, {
    required String idempotencyKey,
    required String outcome,
    required String resolution,
    int? refundTenge,
    String? orderAction,
    int? amountTenge,
  }) async {
    final j = await _call(
      'POST',
      '/${Uri.encodeComponent(id)}/decision',
      idempotencyKey: idempotencyKey,
      body: {
        'outcome': outcome,
        'resolution': resolution.trim(),
        'refundTenge': ?refundTenge,
        'orderAction': ?orderAction,
        'amountTenge': ?amountTenge,
      },
    );
    return (
      dispute: parseDisputeCaseDetail(j['dispute'] as Map<String, dynamic>),
      refundedTenge: j['refundedTenge'] as int,
      returnRequestedTenge: (j['returnRequestedTenge'] as int?) ?? 0,
      replayed: j['replayed'] as bool? ?? false,
    );
  }
}
