import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart';

import 'models.dart';
import '../net/control_timeouts.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(
  http.BaseRequest Function() build,
);

abstract class DisputesApi {
  /// Every dispute, newest first (server cap applies; counts are lower bounds there).
  Future<List<Dispute>> list();

  /// Decides a dispute. The server answers 409 when it was already decided.
  Future<Dispute> resolve(
    String id, {
    required DisputeOutcome outcome,
    required String resolution,
  });

  /// The dispute thread (consumer/pro/control messages with their photos).
  Future<List<ThreadMessage>> messages(String disputeId);

  /// Posts a Control message; the client-generated id makes retries replay-safe.
  Future<void> sendMessage(String disputeId, String body, {String? id});

  /// Fresh short-lived read URL for a thread photo. A credential: never store or log it.
  Future<String> photoViewUrl(String disputeId, String photoId);
}

/// Control part of the Home Services contract (`/api/v1/control/disputes`). The role and audience are enforced by the server.
class HttpDisputesApi implements DisputesApi {
  HttpDisputesApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  Future<Object?> _json(http.BaseRequest Function() build) =>
      controlJson(send, timeout, build);

  http.Request _req(String method, String path) =>
      http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers['Accept'] = 'application/json';

  @override
  Future<List<Dispute>> list() async {
    final body = await _json(() => _req('GET', '/api/v1/control/disputes'));
    return [
      for (final j in body as List<dynamic>)
        _dispute(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ThreadMessage>> messages(String disputeId) async {
    final body = await _json(
      () => _req('GET', '/api/v1/control/disputes/$disputeId/messages'),
    );
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ThreadMessage(
          id: j['id'] as String,
          authorRole: (j['authorRole'] as String?) ?? 'control',
          body: (j['body'] as String?) ?? '',
          createdAt: _wall(j['createdAt'] as String),
          photos: [
            for (final p
                in ((j['photos'] as List<dynamic>?) ?? const [])
                    .cast<Map<String, dynamic>>())
              ThreadPhoto(
                id: p['id'] as String,
                contentType:
                    (p['contentType'] as String?) ?? 'application/octet-stream',
                sizeBytes: ((p['sizeBytes'] as num?) ?? 0).toInt(),
              ),
          ],
        ),
    ];
  }

  @override
  Future<void> sendMessage(String disputeId, String body, {String? id}) async {
    await _json(
      () => _req('POST', '/api/v1/control/disputes/$disputeId/messages')
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'id': id ?? requestUuid(), 'body': body.trim()}),
    );
  }

  @override
  Future<String> photoViewUrl(String disputeId, String photoId) async {
    final body = await _json(
      () => _req(
        'GET',
        '/api/v1/control/disputes/$disputeId/photos/$photoId/view',
      ),
    );
    return (body as Map<String, dynamic>)['url'] as String;
  }

  static String requestUuid() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String h(int i) => bytes[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
  }

  @override
  Future<Dispute> resolve(
    String id, {
    required DisputeOutcome outcome,
    required String resolution,
  }) async {
    final body = await _json(
      () => _req('POST', '/api/v1/control/disputes/$id/resolve')
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({
          'outcome': outcome.name,
          'resolution': resolution.trim(),
        }),
    );
    return _dispute(body as Map<String, dynamic>);
  }

  static Dispute _dispute(Map<String, dynamic> j) => Dispute(
    id: j['id'] as String,
    bookingId: j['bookingId'] as String,
    reason: (j['reason'] as String?) ?? 'other',
    description: (j['description'] as String?) ?? '',
    status: switch (j['status']) {
      'resolved' => DisputeStatus.resolved,
      'rejected' => DisputeStatus.rejected,
      'cancelled' => DisputeStatus.cancelled,
      _ => DisputeStatus.open,
    },
    resolution: j['resolution'] as String?,
    createdAt: _wall(j['createdAt'] as String),
    resolvedAt: j['resolvedAt'] == null
        ? null
        : _wall(j['resolvedAt'] as String),
    orderNumber: (j['orderNumber'] as String?) ?? '',
    serviceTitle: (j['serviceTitle'] as String?) ?? '',
    partnerName: (j['partnerName'] as String?) ?? '',
    specialistName: j['specialistName'] as String?,
    priceType: j['priceType'] as String?,
    priceFrom: (j['priceFrom'] as num?)?.toInt(),
    currency: j['currency'] as String?,
    slot: j['slot'] == null ? null : _wall(j['slot'] as String),
    completedAt: j['completedAt'] == null
        ? null
        : _wall(j['completedAt'] as String),
  );

  static DateTime wall(String iso) => _wall(iso);

  static DateTime _wall(String iso) => CityTime.tryParse(iso) ?? (throw const ControlApiException(200, 'bad_time'));
}

/// Sends a Control request and decodes the JSON body (200 or 201). Any other status becomes a [ControlApiException] carrying the
/// server's problem code and correlation id when the body has them.
Future<Object?> controlJson(
  AuthorizedSend send,
  Duration timeout,
  http.BaseRequest Function() build,
) async {
  final res = await send(build).timeout(timeout);
  if (res.statusCode == 200 || res.statusCode == 201) {
    return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
  }
  if (res.statusCode == 204) return null;
  var code = 'http_${res.statusCode}';
  String? cid;
  try {
    final p = jsonDecode(utf8.decode(res.bodyBytes));
    if (p is Map) {
      code = (p['code'] as String?) ?? code;
      cid = p['correlationId'] as String?;
    }
  } on FormatException {
    // not a problem body (proxy page, cold start): keep the status-based code
  }
  throw ControlApiException(res.statusCode, code, cid);
}

/// The same text keeps its id until the server answers, so a retry after a lost answer is not a second message. A screen
/// owns its outbox, so an id never outlives the operator's session.
class MessageOutbox {
  String? _id, _signature;

  Future<void> send(DisputesApi api, String disputeId, String body) async {
    final signature = '$disputeId\n$body';
    if (signature != _signature) {
      _signature = signature;
      _id = HttpDisputesApi.requestUuid();
    }
    await api.sendMessage(disputeId, body, id: _id);
    _signature = null;
  }
}
