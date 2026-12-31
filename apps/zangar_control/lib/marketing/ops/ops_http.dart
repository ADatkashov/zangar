import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../disputes/disputes_api.dart';
import '../../net/control_timeouts.dart';
import '../marketing_center_api.dart';

/// Transport of the `/api/v1/control/marketing` operational clients: the same base URL and authorized sender as the
/// Marketing Center. Every response is the server's; nothing is filled in on the client.
class OpsHttp {
  OpsHttp(this.baseUrl, this.send, {this.timeout = ControlTimeouts.coldStart});

  static OpsHttp? of(MarketingCenterApi? c) =>
      c is HttpMarketingCenterApi ? OpsHttp(c.baseUrl, c.send, timeout: c.timeout) : null;

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> call(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
  }) =>
      root(method, '/api/v1/control/marketing$path', query: query, body: body);

  /// A request outside the marketing prefix (public catalog reads and the vertical settings) on the same service.
  Future<Object?> root(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
  }) {
    final params = {
      for (final e in query.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    final uri = Uri.parse('$baseUrl$path')
        .replace(queryParameters: params.isEmpty ? null : params);
    return controlJson(send, timeout, () {
      final r = http.Request(method, uri)..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
  }

  Future<Map<String, dynamic>> object(String method, String path, {Map<String, String> query = const {}, Object? body}) async =>
      await call(method, path, query: query, body: body) as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> list(String path, {Map<String, String> query = const {}}) async =>
      opsRows(await call('GET', path, query: query));
}

List<Map<String, dynamic>> opsRows(Object? v) => ((v ?? const <dynamic>[]) as List<dynamic>).cast<Map<String, dynamic>>();
int opsInt(Object? v) => (v as num?)?.toInt() ?? 0;
int? opsIntOrNull(Object? v) => (v as num?)?.toInt();

/// Server timestamps in the business time zone; absent stays absent.
DateTime? opsTime(Object? v) => v == null ? null : HttpDisputesApi.wall(v as String);
