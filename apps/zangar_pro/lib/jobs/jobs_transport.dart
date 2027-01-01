import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:zangar_identity/zangar_identity.dart' show IdentityNetworkException;

import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(
  http.BaseRequest Function() build,
);

class JobsTransport {
  const JobsTransport(this.baseUrl, this.send, this.timeout);

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  /// Build a fresh request on every session retry, including the JSON body.
  Future<Object?> request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, String> headers = const {},
    int okStatus = 200,
    int? alsoOk,
  }) => _json(
    () {
      final request = http.Request(
        method,
        Uri.parse('$baseUrl/api/v1/pro/$path'),
      )..headers['Accept'] = 'application/json';
      request.headers.addAll(headers);
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      return request;
    },
    okStatus: okStatus,
    alsoOk: alsoOk,
  );

  Future<Object?> _json(
    http.BaseRequest Function() build, {
    int okStatus = 200,
    int? alsoOk,
  }) async {
    final http.Response res;
    try {
      res = await send(build).timeout(timeout);
    } on SocketException {
      // IOClient wraps socket failures into a ClientException that implements
      // SocketException, so this one clause covers raw and wrapped failures.
      throw const JobsApiException(0, 'offline');
    } on IdentityNetworkException {
      // The token had to be refreshed first and Identity could not be reached.
      throw const JobsApiException(0, 'offline');
    } on TimeoutException {
      throw const JobsApiException(0, 'offline');
    }
    if (res.statusCode == okStatus || res.statusCode == alsoOk) {
      return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    }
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
}
