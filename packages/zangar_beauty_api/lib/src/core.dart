import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Sends a request, adding the caller's access token when there is one (`IdentitySession.send`).
typedef BeautySend = Future<http.Response> Function(http.BaseRequest Function() build);

/// A refused or failed Beauty request. [offline] means no answer arrived at all.
class BeautyException implements Exception {
  const BeautyException(this.code, {this.offline = false});
  final String code;
  final bool offline;

  @override
  String toString() => 'BeautyException($code)';
}

/// JSON transport of the Beauty service shared by the role APIs (`/api/v1/*`).
class BeautyTransport {
  const BeautyTransport({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final BeautySend send;
  final Duration timeout;

  Future<Object?> call(
    String method,
    String path, {
    Object? body,
    Map<String, Object?> query = const {},
    Map<String, String> headers = const {},
    void Function(Map<String, String> headers)? onHeaders,
  }) async {
    final params = <String, Object>{
      for (final e in query.entries)
        if (e.value != null) e.key: e.value is List ? [for (final v in e.value! as List) '$v'] : '${e.value}',
    };
    final uri = Uri.parse('$baseUrl/api/v1$path').replace(queryParameters: params.isEmpty ? null : params);
    final http.Response response;
    try {
      response = await send(() {
        final request = http.Request(method, uri)
          ..headers['Accept'] = 'application/json'
          ..headers.addAll(headers);
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        return request;
      }).timeout(timeout);
    } on Exception {
      throw const BeautyException('offline', offline: true);
    }
    onHeaders?.call(response.headers);
    Object? decoded;
    try {
      if (response.bodyBytes.isNotEmpty) decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      onHeaders?.call(response.headers);
      return decoded;
    }
    final code = decoded is Map ? decoded['code'] as String? : null;
    throw BeautyException(code ?? 'http_${response.statusCode}');
  }

  Future<Map<String, dynamic>> object(String method, String path,
      {Object? body, Map<String, Object?> query = const {}, Map<String, String> headers = const {}}) async {
    final result = await call(method, path, body: body, query: query, headers: headers);
    if (result is Map<String, dynamic>) return result;
    throw const BeautyException('invalid_response');
  }

  /// One page of a list; [hasNext] is the server's `X-Has-Next`.
  Future<({List<T> items, bool hasNext})> page<T>(String path, T Function(Map<String, dynamic>) parse, {Map<String, Object?> query = const {}}) async {
    var hasNext = false;
    final items = await list(path, parse, query: query, onHeaders: (h) => hasNext = h['x-has-next'] == 'true');
    return (items: items, hasNext: hasNext);
  }

  Future<List<T>> list<T>(String path, T Function(Map<String, dynamic>) parse,
      {Map<String, Object?> query = const {}, void Function(Map<String, String> headers)? onHeaders}) async {
    final result = await call('GET', path, query: query, onHeaders: onHeaders);
    if (result is! List) throw const BeautyException('invalid_response');
    return [for (final item in result) parse(item as Map<String, dynamic>)];
  }
}
