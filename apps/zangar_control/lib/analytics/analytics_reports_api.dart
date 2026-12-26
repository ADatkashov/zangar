import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Analytics retention (095) and reports (096) over `/api/v1/control/analytics`. Responses stay as the server's JSON maps:
/// the screens read documented keys (see OpenAPI) and show an honest absence for a null value.
abstract class AnalyticsReportsApi {
  Future<Map<String, dynamic>> retention({DateTime? from, DateTime? to});

  Future<Map<String, dynamic>> preview(ReportParams params);

  /// Server-generated CSV; `truncated` is true when the 10,000 row cap cut the file.
  Future<({Uint8List bytes, bool truncated})> exportCsv(ReportParams params);

  Future<List<Map<String, dynamic>>> templates();

  Future<Map<String, dynamic>> saveTemplate(String name, ReportParams params);

  Future<void> deleteTemplate(String id);
}

class ReportParams {
  const ReportParams({
    required this.type,
    required this.from,
    required this.to,
    this.group,
    this.city,
    this.categoryId,
    this.partnerId,
    this.statuses = const [],
    this.paidOnly = false,
  });

  final String type;
  final DateTime from;
  final DateTime to;
  final String? group;
  final String? city;
  final String? categoryId;
  final String? partnerId;
  final List<String> statuses;
  final bool paidOnly;

  Map<String, dynamic> toTemplateParams() => {
    if (group != null) 'group': group,
    if (city != null && city!.trim().isNotEmpty) 'city': city!.trim(),
    if (categoryId != null) 'categoryId': categoryId,
    if (partnerId != null) 'partnerId': partnerId,
    'statuses': statuses,
    'paidOnly': paidOnly,
  };

  Map<String, dynamic> toQuery() => {
    'type': type,
    'from': from.toUtc().toIso8601String(),
    'to': to.toUtc().toIso8601String(),
    if (group != null) 'group': group,
    if (city != null && city!.trim().isNotEmpty) 'city': city!.trim(),
    if (categoryId != null) 'categoryId': categoryId,
    if (partnerId != null) 'partnerId': partnerId,
    if (statuses.isNotEmpty) 'status': statuses,
    if (paidOnly) 'paidOnly': 'true',
  };
}

class HttpAnalyticsReportsApi implements AnalyticsReportsApi {
  HttpAnalyticsReportsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Uri _uri(String path, [Map<String, dynamic>? q]) => Uri.parse(
    '$baseUrl/api/v1/control/analytics$path',
  ).replace(queryParameters: q == null || q.isEmpty ? null : q);

  Future<Object?> _json(String method, Uri uri, [String? body]) =>
      controlJson(send, timeout, () {
        final r = http.Request(method, uri)
          ..headers['Accept'] = 'application/json';
        if (body != null) {
          r.headers['Content-Type'] = 'application/json';
          r.body = body;
        }
        return r;
      });

  @override
  Future<Map<String, dynamic>> retention({DateTime? from, DateTime? to}) async =>
      (await _json('GET', _uri('/retention', {
            if (from != null) 'from': from.toUtc().toIso8601String(),
            if (to != null) 'to': to.toUtc().toIso8601String(),
          })))!
          as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> preview(ReportParams p) async =>
      (await _json('GET', _uri('/reports/preview', p.toQuery())))!
          as Map<String, dynamic>;

  @override
  Future<({Uint8List bytes, bool truncated})> exportCsv(ReportParams p) async {
    final res = await send(
      () => http.Request('GET', _uri('/reports/export', p.toQuery()))
        ..headers['Accept'] = 'text/csv',
    ).timeout(timeout);
    if (res.statusCode != 200) {
      throw StateError('export_failed_${res.statusCode}');
    }
    return (
      bytes: res.bodyBytes,
      truncated: res.headers['x-report-truncated'] == 'true',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> templates() async => [
    for (final j
        in (await _json('GET', _uri('/reports/templates')))! as List<dynamic>)
      j as Map<String, dynamic>,
  ];

  @override
  Future<Map<String, dynamic>> saveTemplate(
    String name,
    ReportParams p,
  ) async => (await _json(
    'POST',
    _uri('/reports/templates'),
    jsonEncode({
      'name': name,
      'type': p.type,
      'params': p.toTemplateParams(),
    }),
  ))! as Map<String, dynamic>;

  @override
  Future<void> deleteTemplate(String id) async {
    await _json('DELETE', _uri('/reports/templates/$id'));
  }
}
