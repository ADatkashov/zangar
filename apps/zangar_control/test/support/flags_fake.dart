import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_control/flags/flags_api.dart';

/// The feature-flags service in memory, behind the real [FlagsApi]. The keys are the platform's direction switches.
class FakeFlags {
  FakeFlags({this.status = 200});

  int status;
  final flags = <String, bool>{'beauty.enabled': true, 'home_services.enabled': true};
  final writes = <String>[];

  late final api = FlagsApi(baseUrl: 'https://flags.test', send: _send);

  Future<http.Response> _send(http.BaseRequest Function() build) async {
    final request = build() as http.Request;
    if (status != 200) return _json({'code': 'http_$status'}, status);
    if (request.method == 'PUT') {
      final key = request.url.pathSegments.last;
      final enabled = (jsonDecode(request.body) as Map)['enabled'] as bool;
      flags[key] = enabled;
      writes.add('PUT ${request.url.path} $enabled');
      return _json(_view(key), 200);
    }
    return _json([for (final key in flags.keys) _view(key)], 200);
  }

  Map<String, Object?> _view(String key) =>
      {'key': key, 'enabled': flags[key], 'updatedAt': '2026-12-28T10:00:00Z', 'updatedBy': 'op-1'};

  static http.Response _json(Object body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});
}
