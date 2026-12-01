@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

// Runs against the LOCAL Keycloak stack (platform/identity/scripts/local-up.sh). Skipped when KC_URL is not set.
final env = Platform.environment;
final kc = env['KC_URL'];
final realm = env['KC_REALM'] ?? 'zangar-local';

/// Counts requests per grant type so the test can prove single-flight on the wire.
class CountingClient extends http.BaseClient {
  CountingClient(this._inner);
  final http.Client _inner;
  final grants = <String, int>{};
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request is http.Request && request.url.path.endsWith('/token')) {
      final g = request.bodyFields['grant_type'] ?? '?';
      grants[g] = (grants[g] ?? 0) + 1;
    }
    return _inner.send(request);
  }
}

/// A "system browser" for tests: walks the real Keycloak phone-OTP screens over HTTP and returns the app callback URI.
class HeadlessBrowser implements AuthBrowser {
  HeadlessBrowser(this.phone, this.adminToken);
  final String phone;
  final Future<String> Function() adminToken;
  final _cookies = <String, String>{};

  Future<http.Response> _send(String method, Uri url, {Map<String, String>? form}) async {
    final c = http.Client();
    final r = http.Request(method, url)..followRedirects = false;
    if (_cookies.isNotEmpty) r.headers['Cookie'] = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    if (form != null) r.bodyFields = form;
    final res = await http.Response.fromStream(await c.send(r));
    final setCookie = res.headers['set-cookie'];
    if (setCookie != null) {
      for (final m in RegExp(r'(?:^|, )([A-Za-z0-9_.-]+)=([^;,]*)').allMatches(setCookie)) {
        _cookies[m.group(1)!] = m.group(2)!;
      }
    }
    c.close();
    return res;
  }

  String _action(String html, String marker) {
    for (final m in RegExp(r'<form\b[^>]*action="([^"]+)"[^>]*>(.*?)</form>', dotAll: true).allMatches(html)) {
      if (m.group(2)!.contains(marker)) return m.group(1)!.replaceAll('&amp;', '&');
    }
    throw StateError('form with $marker not found');
  }

  Future<String> _smsCode() async {
    for (var i = 0; i < 40; i++) {
      final r = await http.get(Uri.parse('$kc/realms/$realm/zangar-test-sms/last?phone=${Uri.encodeQueryComponent(phone)}'),
          headers: {'Authorization': 'Bearer ${await adminToken()}'});
      if (r.statusCode == 200) return RegExp(r'(\d{6})').firstMatch(json.decode(r.body)['text'] as String)!.group(1)!;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw StateError('no sms');
  }

  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    final page = await _send('GET', url);
    final withPhone = await _send('POST', Uri.parse(_action(page.body, 'name="phone"')), form: {'phone': phone});
    final done = await _send('POST', Uri.parse(_action(withPhone.body, 'name="code"')), form: {'code': await _smsCode()});
    final loc = done.headers['location'];
    return loc == null ? null : Uri.parse(loc);
  }
}

Future<String> adminToken() async {
  final r = await http.post(Uri.parse('$kc/realms/master/protocol/openid-connect/token'),
      body: {'grant_type': 'password', 'client_id': 'admin-cli', 'username': env['KC_ADMIN_USER']!, 'password': env['KC_ADMIN_PASSWORD']!});
  return json.decode(r.body)['access_token'] as String;
}

Future<(String id, String phone)> createUser() async {
  final rng = Random.secure();
  final phone = '+7701${List.generate(7, (_) => rng.nextInt(10)).join()}';
  final name = 'dart-${rng.nextInt(1 << 30)}';
  final h = {'Authorization': 'Bearer ${await adminToken()}', 'Content-Type': 'application/json'};
  final c = await http.post(Uri.parse('$kc/admin/realms/$realm/users'),
      headers: h,
      body: json.encode({'username': name, 'enabled': true, 'attributes': {'phone_number': [phone], 'phone_number_verified': ['true']}}));
  expect(c.statusCode, 201);
  final u = json.decode((await http.get(Uri.parse('$kc/admin/realms/$realm/users?username=$name&exact=true'), headers: h)).body) as List<dynamic>;
  return ((u.first as Map<String, dynamic>)['id'] as String, phone);
}

void main() {
  final skip = kc == null ? 'set KC_URL, KC_ADMIN_USER, KC_ADMIN_PASSWORD (local Keycloak stack)' : null;

  test('real login (PKCE S256, state, nonce, phone OTP) and 25 concurrent refreshes make ONE token request and keep the token family alive', () async {
    final (id, phone) = await createUser();
    final counting = CountingClient(http.Client());
    final cfg = IdentityConfig(issuer: '$kc/realms/$realm', clientId: 'zangar-client', redirectUri: 'zangar://callback');
    final session = IdentitySession(config: cfg, store: InMemoryStore(), browser: HeadlessBrowser(phone, adminToken), httpClient: counting);
    try {
      await session.login();
      expect(session.state, AuthState.authenticated);
      expect(counting.grants['authorization_code'], 1);

      final tokens = await Future.wait(List.generate(25, (_) => session.accessToken(forceRefresh: true)));
      expect(counting.grants['refresh_token'], 1, reason: 'single-flight on the wire');
      expect(tokens.toSet().length, 1);

      // The family must still be alive: a later refresh succeeds (parallel refreshes of one token would have revoked it).
      expect(await session.accessToken(forceRefresh: true), isNot(tokens.first));
      expect(session.state, AuthState.authenticated);

      await session.logout();
      expect(session.state, AuthState.unauthenticated);
    } finally {
      await http.delete(Uri.parse('$kc/admin/realms/$realm/users/$id'), headers: {'Authorization': 'Bearer ${await adminToken()}'});
    }
  }, skip: skip, timeout: const Timeout(Duration(minutes: 2)));
}
