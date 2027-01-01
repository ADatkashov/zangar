import 'dart:convert';

import '../config.dart';

import 'package:http/http.dart' as http;

import 'models.dart' show OrdersApiException;
import 'orders_api.dart' show AuthorizedSend, HttpOrdersApi, OrdersApi;

/// Where a work stage stands. A stage only moves forward: pending, in progress, done.
enum StageStatus { pending, inProgress, done }

/// One stage of the order's work plan (ref 24 «Этапы работ»), as the server stored it.
class WorkStage {
  const WorkStage({required this.id, required this.position, required this.title, required this.status, this.startedAt, this.doneAt});
  final String id;
  final int position;
  final String title;
  final StageStatus status;
  final DateTime? startedAt;
  final DateTime? doneAt;
}

/// The master's current comment (ref 24 «Комментарий мастера»); [byBusiness] when the company wrote it.
class MasterNote {
  const MasterNote({required this.comment, required this.byBusiness, this.updatedAt});
  final String comment;
  final bool byBusiness;
  final DateTime? updatedAt;
}

/// Stages plus the master comment of one order. Photos stay on the photo endpoints.
class WorkReport {
  const WorkReport({this.stages = const [], this.note});
  final List<WorkStage> stages;
  final MasterNote? note;

  int get doneCount => stages.where((s) => s.status == StageStatus.done).length;
}

/// One priced line of an estimate revision: kind is `service` or `material`.
class EstimateDraftLine {
  const EstimateDraftLine({required this.kind, required this.title, required this.qty, required this.unit, required this.unitPriceTenge});
  final String kind;
  final String title;
  final int qty;
  final String unit;
  final int unitPriceTenge;
  int get totalTenge => qty * unitPriceTenge;
}

/// The partner side of the order execution report (refs 24/25): work stages, master comment, estimate proposal and revision.
/// Kept apart from [OrdersApi] so fakes and older call sites are unaffected; [forOrders] resolves an implementation or null.
abstract class WorkReportApi {
  Future<WorkReport> report(String orderId);
  Future<WorkStage> addStage(String orderId, String title, {String? idempotencyKey});
  Future<WorkStage> moveStage(String orderId, String stageId, StageStatus to);
  Future<MasterNote> setComment(String orderId, String comment);

  /// Proposes the price of an order on site; the customer decides. 409 `estimate_pending` while another one waits.
  Future<void> proposeEstimate(String orderId, {required bool extra, required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines});

  /// Replaces an open estimate (the server recomputes nothing: it checks that [amountTenge] equals the sum of the lines).
  Future<void> reviseEstimate(String orderId, String estimateId, {required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines});

  /// The real client when [api] talks HTTP, the fake itself when it also implements this contract, otherwise null (feature hidden).
  static WorkReportApi? forOrders(OrdersApi api) {
    if (api is WorkReportApi) return api as WorkReportApi;
    if (api is HttpOrdersApi) return HttpWorkReportApi(baseUrl: api.baseUrl, send: api.send, timeout: api.timeout);
    return null;
  }
}

class HttpWorkReportApi implements WorkReportApi {
  HttpWorkReportApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(String method, String path, {Object? body, Map<String, String>? headers, Set<int> ok = const {200}}) async {
    final res = await send(() {
      final r = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
      headers?.forEach((k, v) => r.headers[k] = v);
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    }).timeout(timeout);
    Object? decoded;
    try {
      decoded = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      decoded = null; // proxy page or cold start: keep the status-based code
    }
    if (ok.contains(res.statusCode)) return decoded is Map<String, dynamic> ? decoded : const {};
    final code = decoded is Map ? (decoded['code'] as String?) ?? 'http_${res.statusCode}' : 'http_${res.statusCode}';
    throw OrdersApiException(res.statusCode, code, decoded is Map ? decoded['correlationId'] as String? : null);
  }

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');
  static DateTime? _wall(Object? iso) {
    final m = iso is String ? _wallRe.firstMatch(iso) : null;
    return m == null ? null : DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
  }

  static WorkStage _stage(Map<String, dynamic> j) => WorkStage(
    id: j['id'] as String,
    position: (j['position'] as num).toInt(),
    title: j['title'] as String,
    status: switch (j['status']) {
      'done' => StageStatus.done,
      'in_progress' => StageStatus.inProgress,
      _ => StageStatus.pending,
    },
    startedAt: _wall(j['startedAt']),
    doneAt: _wall(j['doneAt']),
  );

  static MasterNote _note(Map<String, dynamic> j) =>
      MasterNote(comment: j['comment'] as String, byBusiness: j['updatedBy'] == 'business', updatedAt: _wall(j['updatedAt']));

  @override
  Future<WorkReport> report(String orderId) async {
    final j = await _call('GET', '/api/v1/partner/booking-requests/$orderId/work-report');
    final note = j['masterComment'];
    return WorkReport(
      stages: [for (final s in (j['stages'] as List<dynamic>? ?? const [])) _stage(s as Map<String, dynamic>)]..sort((a, b) => a.position.compareTo(b.position)),
      note: note is Map<String, dynamic> ? _note(note) : null,
    );
  }

  @override
  Future<WorkStage> addStage(String orderId, String title, {String? idempotencyKey}) async => _stage(await _call(
    'POST',
    '/api/v1/partner/booking-requests/$orderId/stages',
    body: {'title': title},
    headers: idempotencyKey == null ? null : {'Idempotency-Key': idempotencyKey},
    ok: const {200, 201},
  ));

  @override
  Future<WorkStage> moveStage(String orderId, String stageId, StageStatus to) async => _stage(await _call(
    'PATCH',
    '/api/v1/partner/booking-requests/$orderId/stages/$stageId',
    body: {'status': switch (to) { StageStatus.pending => 'pending', StageStatus.inProgress => 'in_progress', StageStatus.done => 'done' }},
  ));

  @override
  Future<MasterNote> setComment(String orderId, String comment) async =>
      _note(await _call('PUT', '/api/v1/partner/booking-requests/$orderId/master-comment', body: {'comment': comment}));

  static Map<String, dynamic> _estimateBody(String title, int amountTenge, String? note, List<EstimateDraftLine> lines) => {
    'title': title,
    'amountTenge': amountTenge,
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    'lines': [
      for (final l in lines) {'kind': l.kind, 'title': l.title, 'qty': l.qty, 'unit': l.unit, 'unitPriceTenge': l.unitPriceTenge},
    ],
  };

  @override
  Future<void> proposeEstimate(String orderId, {required bool extra, required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines}) async {
    await _call('POST', '/api/v1/partner/booking-requests/$orderId/estimates',
        body: {'kind': extra ? 'extra' : 'estimate', ..._estimateBody(title, amountTenge, note, lines)}, ok: const {201});
  }

  @override
  Future<void> reviseEstimate(String orderId, String estimateId, {required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines}) async {
    await _call('PUT', '/api/v1/partner/booking-requests/$orderId/estimates/$estimateId', body: _estimateBody(title, amountTenge, note, lines));
  }
}
