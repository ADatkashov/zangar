import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Transport for authenticated requests: the app passes `session.send` (Bearer + refresh-once).
typedef AuthedSend = Future<http.Response> Function(http.BaseRequest Function() build);

class PushApiException implements Exception {
  const PushApiException(this.status);
  final int status;
  @override
  String toString() => 'PushApiException($status)';
}

/// `/api/v1/notifications/devices` and `/preferences` of the owning backend (Home Services; Beauty reuses the same shape).
class PushApi {
  PushApi({required this.baseUrl, required this.send});

  final String baseUrl;
  final AuthedSend send;

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse('$baseUrl/api/v1/notifications$path').replace(queryParameters: query);

  Future<void> register({required PushApp app, required String installationId, required String token, required String locale}) async {
    final body = jsonEncode({'app': app.wire, 'installationId': installationId, 'platform': 'android', 'token': token, 'locale': locale});
    final r = await send(() => http.Request('PUT', _uri('/devices'))
      ..headers['content-type'] = 'application/json'
      ..body = body);
    if (r.statusCode != 204 && r.statusCode != 200) throw PushApiException(r.statusCode);
  }

  Future<void> revoke({required PushApp app, required String installationId}) async {
    final r = await send(() => http.Request('DELETE', _uri('/devices', {'app': app.wire, 'installationId': installationId})));
    if (r.statusCode != 204 && r.statusCode != 200 && r.statusCode != 404) throw PushApiException(r.statusCode);
  }

  Future<Map<String, dynamic>> _preferences(PushApp app) async {
    final r = await send(() => http.Request('GET', _uri('/preferences', {'app': app.wire})));
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  Future<bool> pushEnabled(PushApp app) async => (await _preferences(app))['pushEnabled'] != false;

  /// Privacy: when true the notification text carries no order number, service or time.
  Future<bool> hideDetails(PushApp app) async => (await _preferences(app))['hideDetails'] == true;

  Future<void> setHideDetails(PushApp app, bool hide) async {
    final r = await send(() => http.Request('PUT', _uri('/preferences', {'app': app.wire}))
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode({'hideDetails': hide}));
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
  }

  Future<void> setPushEnabled(PushApp app, bool enabled) async {
    final body = jsonEncode({'pushEnabled': enabled});
    final r = await send(() => http.Request('PUT', _uri('/preferences', {'app': app.wire}))
      ..headers['content-type'] = 'application/json'
      ..body = body);
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
  }
}
