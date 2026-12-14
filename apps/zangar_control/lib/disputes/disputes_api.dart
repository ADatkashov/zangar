import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(http.BaseRequest Function() build);

abstract class DisputesApi {
  /// Open disputes, oldest first (server order).
  Future<List<Dispute>> open();

  /// Decides a dispute. The server answers 409 when it was already decided.
  Future<Dispute> resolve(String id, {required DisputeOutcome outcome, required String resolution});
}

/// Control part of the Home Services contract (`/api/v1/control/disputes`). The role and audience are enforced by the server.
class HttpDisputesApi implements DisputesApi {
  HttpDisputesApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  Future<Object?> _json(http.BaseRequest Function() build) => controlJson(send, timeout, build);

  http.Request _req(String method, String path) => http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';

  @override
  Future<List<Dispute>> open() async {
    final body = await _json(() => _req('GET', '/api/v1/control/disputes'));
    return [for (final j in body as List<dynamic>) _dispute(j as Map<String, dynamic>)];
  }

  @override
  Future<Dispute> resolve(String id, {required DisputeOutcome outcome, required String resolution}) async {
    final body = await _json(() => _req('POST', '/api/v1/control/disputes/$id/resolve')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'outcome': outcome.name, 'resolution': resolution.trim()}));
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
          _ => DisputeStatus.open,
        },
        resolution: j['resolution'] as String?,
        createdAt: _wall(j['createdAt'] as String),
      );

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

  static DateTime wall(String iso) => _wall(iso);

  static DateTime _wall(String iso) {
    final m = _wallRe.firstMatch(iso);
    if (m == null) throw const ControlApiException(200, 'bad_time');
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
  }
}

/// Sends a Control request and decodes the JSON body (200 or 201). Any other status becomes a [ControlApiException] carrying the
/// server's problem code and correlation id when the body has them.
Future<Object?> controlJson(AuthorizedSend send, Duration timeout, http.BaseRequest Function() build) async {
  final res = await send(build).timeout(timeout);
  if (res.statusCode == 200 || res.statusCode == 201) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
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
