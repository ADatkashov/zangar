import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Settings read models and maintenance controls (slots 112, 115, 117) over `/api/v1/control/settings`. Integration
/// statuses are connected | sandbox | not_configured | external | not_available and are shown as such, never as a
/// fabricated "connected".
abstract class PlatformSettingsApi {
  Future<Map<String, dynamic>> notifications({
    String? app,
    String? category,
    String? q,
    int offset = 0,
    int limit = 20,
  });

  Future<Map<String, dynamic>> integrations();

  Future<Map<String, dynamic>> maintenance();

  Future<Map<String, dynamic>> setMaintenanceMode({
    required bool enabled,
    String? message,
  });

  Future<Map<String, dynamic>> scheduleWindow({
    required DateTime startsAt,
    required DateTime endsAt,
    required String reason,
  });

  Future<Map<String, dynamic>> clearWindow();

  Future<Map<String, dynamic>> integrityCheck();

  Future<Map<String, dynamic>> orderPolicy();

  /// [version] is the one read; the server refuses a stale write.
  Future<Map<String, dynamic>> setOrderPolicy({
    required int decisionWindowMinutes,
    required int minLeadMinutes,
    required int version,
  });
}

class HttpPlatformSettingsApi implements PlatformSettingsApi {
  HttpPlatformSettingsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/control/settings$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
    final json = await controlJson(send, timeout, () {
      final r = http.Request(method, uri)
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return json! as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> notifications({
    String? app,
    String? category,
    String? q,
    int offset = 0,
    int limit = 20,
  }) => _call(
    'GET',
    '/notifications',
    query: {
      if (app != null && app.isNotEmpty) 'app': app,
      if (category != null && category.isNotEmpty) 'category': category,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'offset': '$offset',
      'limit': '$limit',
    },
  );

  @override
  Future<Map<String, dynamic>> integrations() => _call('GET', '/integrations');

  @override
  Future<Map<String, dynamic>> maintenance() => _call('GET', '/maintenance');

  @override
  Future<Map<String, dynamic>> setMaintenanceMode({
    required bool enabled,
    String? message,
  }) => _call(
    'PUT',
    '/maintenance/mode',
    body: {
      'enabled': enabled,
      if (message != null && message.trim().isNotEmpty)
        'message': message.trim(),
    },
  );

  @override
  Future<Map<String, dynamic>> scheduleWindow({
    required DateTime startsAt,
    required DateTime endsAt,
    required String reason,
  }) => _call(
    'PUT',
    '/maintenance/window',
    body: {
      'startsAt': startsAt.toUtc().toIso8601String(),
      'endsAt': endsAt.toUtc().toIso8601String(),
      'reason': reason,
    },
  );

  @override
  Future<Map<String, dynamic>> clearWindow() =>
      _call('DELETE', '/maintenance/window');

  @override
  Future<Map<String, dynamic>> integrityCheck() =>
      _call('POST', '/maintenance/integrity-check');

  @override
  Future<Map<String, dynamic>> orderPolicy() => _call('GET', '/orders');

  @override
  Future<Map<String, dynamic>> setOrderPolicy({
    required int decisionWindowMinutes,
    required int minLeadMinutes,
    required int version,
  }) => _call(
    'PUT',
    '/orders',
    body: {
      'decisionWindowMinutes': decisionWindowMinutes,
      'minLeadMinutes': minLeadMinutes,
      'version': version,
    },
  );
}
