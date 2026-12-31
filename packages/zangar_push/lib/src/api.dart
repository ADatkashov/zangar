import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// Transport for authenticated requests: the app passes `session.send` (Bearer + refresh-once).
typedef AuthedSend = Future<http.Response> Function(http.BaseRequest Function() build);

/// The platform the backend stores with the device: it accepts `android` and `ios` only.
String get pushPlatform => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

class PushApiException implements Exception {
  const PushApiException(this.status);
  final int status;
  @override
  String toString() => 'PushApiException($status)';
}

/// `/api/v1/notifications/devices` and `/preferences` of the owning backend (Home Services; Beauty reuses the same shape).
class PushApi {
  PushApi({required this.baseUrl, required this._send, this.timeout = const Duration(seconds: 60)});

  final String baseUrl;
  final AuthedSend _send;

  /// A request that never answers would otherwise block device registration until the app restarts.
  final Duration timeout;

  Future<http.Response> send(http.BaseRequest Function() build) => _send(build).timeout(timeout);

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse('$baseUrl/api/v1/notifications$path').replace(queryParameters: query);

  Future<void> register({required PushApp app, required String installationId, required String token, required String locale}) async {
    final body = jsonEncode({'app': app.wire, 'installationId': installationId, 'platform': pushPlatform, 'token': token, 'locale': locale});
    final r = await send(() => http.Request('PUT', _uri('/devices'))
      ..headers['content-type'] = 'application/json'
      ..body = body);
    if (r.statusCode != 204 && r.statusCode != 200) throw PushApiException(r.statusCode);
  }

  Future<void> revoke({required PushApp app, required String installationId}) async {
    final r = await send(() => http.Request('DELETE', _uri('/devices', {'app': app.wire, 'installationId': installationId})));
    if (r.statusCode != 204 && r.statusCode != 200 && r.statusCode != 404) throw PushApiException(r.statusCode);
  }

  Future<PushPreferences> preferences(PushApp app) async {
    final r = await send(() => http.Request('GET', _uri('/preferences', {'app': app.wire})));
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
    return PushPreferences.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }

  Future<bool> pushEnabled(PushApp app) async => (await preferences(app)).push;

  /// Partial update: only the given fields change on the server; the stored settings come back.
  Future<PushPreferences> updatePreferences(PushApp app,
      {bool? push, bool? hideDetails, bool? orders, bool? reminders, bool? support}) async {
    final body = jsonEncode({
      'pushEnabled': ?push,
      'hideDetails': ?hideDetails,
      'ordersEnabled': ?orders,
      'remindersEnabled': ?reminders,
      'supportEnabled': ?support,
    });
    final r = await send(() => http.Request('PUT', _uri('/preferences', {'app': app.wire}))
      ..headers['content-type'] = 'application/json'
      ..body = body);
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
    return PushPreferences.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }

  Future<bool> hideDetails(PushApp app) async => (await preferences(app)).hideDetails;

  Future<void> setHideDetails(PushApp app, bool hide) async => updatePreferences(app, hideDetails: hide);

  Future<void> setPushEnabled(PushApp app, bool enabled) async => updatePreferences(app, push: enabled);
}
