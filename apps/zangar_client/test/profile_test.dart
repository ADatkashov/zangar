import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/user_profile.dart';

class FakeProfileServer implements ProfileApi {
  String? name;
  bool offline = false;

  @override
  Future<String?> getDisplayName() async {
    if (offline) throw Exception('offline');
    return name;
  }

  @override
  Future<String> putDisplayName(String n) async {
    if (offline) throw Exception('offline');
    return name = n;
  }
}

void main() {
  test('the name comes from the server, is validated and changes only after the server accepted it', () async {
    final server = FakeProfileServer()..name = 'Айгерим';
    final p = UserProfile(remote: server);
    expect(p.displayName, isNull);
    await p.load();
    expect(p.displayName, 'Айгерим');
    expect(await p.save('   '), isFalse);
    expect(await p.save('x' * 61), isFalse);
    expect(await p.save('  Данияр  '), isTrue);
    expect(p.displayName, 'Данияр');
    server.offline = true;
    expect(await p.save('Другое'), isFalse);
    expect(p.displayName, 'Данияр');
    await p.load();
    expect(p.loadFailed, isTrue);
    p.clear();
    expect(p.displayName, isNull);
  });

  test('HttpBackend speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build() as http.Request;
      seen.add('${r.method} ${r.url.path}');
      if (r.method == 'PUT') {
        expect(jsonDecode(r.body), {'displayName': 'Данияр'});
        return http.Response(jsonEncode({'displayName': 'Данияр'}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(jsonEncode({'displayName': null}), 200);
    }

    final api = HttpBackend(baseUrl: 'https://x.test', send: send);
    expect(await api.getDisplayName(), isNull);
    expect(await api.putDisplayName('Данияр'), 'Данияр');
    expect(seen, ['GET /api/v1/me/profile', 'PUT /api/v1/me/profile']);
  });
}
