import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(http.BaseRequest Function() build);

abstract class JobsApi {
  Future<List<Job>> list();

  /// Returns the updated job, or [JobHandedBack] after `decline`.
  Future<Object> act(String id, JobAction action);
}

/// Real implementation of the Pro part of the Home Services contract. No data is invented on the client.
class HttpJobsApi implements JobsApi {
  HttpJobsApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  static const _paths = {
    JobAction.accept: 'accept',
    JobAction.decline: 'decline',
    JobAction.depart: 'depart',
    JobAction.arrive: 'arrive',
    JobAction.start: 'start',
    JobAction.complete: 'complete',
  };

  Future<Object?> _json(http.BaseRequest Function() build) async {
    final res = await send(build).timeout(timeout);
    if (res.statusCode == 200) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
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
    throw JobsApiException(res.statusCode, code, cid);
  }

  @override
  Future<List<Job>> list() async {
    final body = await _json(() => http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/jobs'))..headers['Accept'] = 'application/json');
    return [for (final j in body as List<dynamic>) _job(j as Map<String, dynamic>)];
  }

  @override
  Future<Object> act(String id, JobAction action) async {
    final body = await _json(() => http.Request('POST', Uri.parse('$baseUrl/api/v1/pro/jobs/$id/${_paths[action]}'))
      ..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    if (body['status'] == 'declined') return JobHandedBack(id);
    return _job(body);
  }

  static Job _job(Map<String, dynamic> j) => Job(
        id: j['id'] as String,
        status: _status(j['status'] as String),
        serviceTitle: j['serviceTitle'] as String,
        slot: _wall(j['slot'] as String),
        street: (j['street'] as String?) ?? '',
        apartment: (j['apartment'] as String?) ?? '',
        note: j['note'] as String?,
        version: (j['version'] as num?)?.toInt() ?? 0,
      );

  static JobStatus _status(String s) => switch (s) {
        'assigned' => JobStatus.assigned,
        'accepted' => JobStatus.accepted,
        'en_route' => JobStatus.enRoute,
        'arrived' => JobStatus.arrived,
        'in_progress' => JobStatus.inProgress,
        'completed' => JobStatus.completed,
        _ => throw JobsApiException(200, 'unknown_status:$s'),
      };

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

  /// The wire time carries the Almaty offset; show its wall clock, independent of the phone's time zone.
  static DateTime _wall(String iso) {
    final m = _wallRe.firstMatch(iso);
    if (m == null) throw JobsApiException(200, 'bad_time');
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
  }
}
