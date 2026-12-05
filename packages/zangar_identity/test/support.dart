// Shared helpers for the integration tests that run against the LOCAL Keycloak stack (skipped when KC_URL is not set).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

final env = Platform.environment;
final kc = env['KC_URL'];
final realm = env['KC_REALM'] ?? 'zangar-local';

/// Counts requests per grant type so a test can prove single-flight on the wire.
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

Future<String> adminToken() async {
  final r = await http.post(Uri.parse('$kc/realms/master/protocol/openid-connect/token'),
      body: {'grant_type': 'password', 'client_id': 'admin-cli', 'username': env['KC_ADMIN_USER']!, 'password': env['KC_ADMIN_PASSWORD']!});
  return json.decode(r.body)['access_token'] as String;
}

/// Base of the "system browser" stand-ins: walks the real Keycloak screens over HTTP and returns the app callback URI.
abstract class HeadlessBase implements AuthBrowser {
  final _cookies = <String, String>{};

  Future<http.Response> send(String method, Uri url, {Map<String, String>? form}) async {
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

  String action(String html, String marker) {
    for (final m in RegExp(r'<form\b[^>]*action="([^"]+)"[^>]*>(.*?)</form>', dotAll: true).allMatches(html)) {
      if (m.group(2)!.contains(marker)) return m.group(1)!.replaceAll('&amp;', '&');
    }
    throw StateError('form with $marker not found');
  }

  bool hasForm(String html, String marker) =>
      RegExp(r'<form\b[^>]*action="([^"]+)"[^>]*>(.*?)</form>', dotAll: true).allMatches(html).any((m) => m.group(2)!.contains(marker));
}

/// The SMS the local stack captured for [phone] (test-only endpoint of the local Keycloak; never exists on DEV or PROD).
Future<String> lastSmsCode(String phone, Future<String> Function() adminTokenFn) async {
  for (var i = 0; i < 40; i++) {
      final r = await http.get(Uri.parse('$kc/realms/$realm/zangar-test-sms/last?phone=${Uri.encodeQueryComponent(phone)}'),
          headers: {'Authorization': 'Bearer ${await adminTokenFn()}'});
      if (r.statusCode == 200) return RegExp(r'(\d{6})').firstMatch(json.decode(r.body)['text'] as String)!.group(1)!;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw StateError('no sms');
}

/// Phone OTP sign-in (consumer, business, pro).
class HeadlessBrowser extends HeadlessBase {
  HeadlessBrowser(this.phone, this.adminTokenFn);
  final String phone;
  final Future<String> Function() adminTokenFn;

  Future<String> _smsCode() => lastSmsCode(phone, adminTokenFn);

  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    final page = await send('GET', url);
    final withPhone = await send('POST', Uri.parse(action(page.body, 'name="phone"')), form: {'phone': phone});
    final done = await send('POST', Uri.parse(action(withPhone.body, 'name="code"')), form: {'code': await _smsCode()});
    final loc = done.headers['location'];
    return loc == null ? null : Uri.parse(loc);
  }
}

/// RFC 6238 (SHA-1, 6 digits, 30 s). Keycloak keeps the secret as raw text.
String totp(String secret, {int offsetSteps = 0}) {
  final counter = DateTime.now().millisecondsSinceEpoch ~/ 1000 ~/ 30 + offsetSteps;
  final msg = List<int>.generate(8, (i) => (counter >> (8 * (7 - i))) & 0xff);
  final d = Hmac(sha1, utf8.encode(secret)).convert(msg).bytes;
  final o = d.last & 0xf;
  final bin = ((d[o] & 0x7f) << 24) | (d[o + 1] << 16) | (d[o + 2] << 8) | d[o + 3];
  return (bin % 1000000).toString().padLeft(6, '0');
}

/// Operator sign-in (control): password + authenticator code, every time.
class ControlBrowser extends HeadlessBase {
  ControlBrowser(this.username, this.password, this.otpSecret);
  final String username;
  final String password;
  final String otpSecret;

  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    final page = await send('GET', url);
    final afterPw = await send('POST', Uri.parse(action(page.body, 'name="username"')), form: {'username': username, 'password': password});
    if (!hasForm(afterPw.body, 'name="otp"')) return null;
    final done = await send('POST', Uri.parse(action(afterPw.body, 'name="otp"')), form: {'otp': totp(otpSecret)});
    final loc = done.headers['location'];
    return loc == null ? null : Uri.parse(loc);
  }
}

class TestUser {
  TestUser(this.id, this.name, this.phone, this.password, this.otpSecret);
  final String id;
  final String name;
  final String phone;
  final String? password;
  final String? otpSecret;
}

/// Admin-provisioned user. [roles] are realm roles (consumer/business/pro/control). [otpSecret] adds password + TOTP credentials.
Future<TestUser> createUser({List<String> roles = const [], String? otpSecret}) async {
  final rng = Random.secure();
  final phone = '+7701${List.generate(7, (_) => rng.nextInt(10)).join()}';
  final name = 'dart-${rng.nextInt(1 << 30)}';
  final password = 'Pw-${rng.nextInt(1 << 30)}-${rng.nextInt(1 << 30)}';
  final h = {'Authorization': 'Bearer ${await adminToken()}', 'Content-Type': 'application/json'};
  final cred = <Map<String, Object?>>[
    {'type': 'password', 'value': password, 'temporary': false},
    if (otpSecret != null)
      {
        'type': 'otp',
        'secretData': json.encode({'value': otpSecret}),
        'credentialData': json.encode({'subType': 'totp', 'digits': 6, 'period': 30, 'algorithm': 'HmacSHA1'}),
      },
  ];
  final c = await http.post(Uri.parse('$kc/admin/realms/$realm/users'),
      headers: h,
      body: json.encode({
        'username': name,
        'enabled': true,
        'credentials': cred,
        'attributes': {'phone_number': [phone], 'phone_number_verified': ['true']},
      }));
  expect(c.statusCode, 201);
  final u = json.decode((await http.get(Uri.parse('$kc/admin/realms/$realm/users?username=$name&exact=true'), headers: h)).body) as List<dynamic>;
  final id = (u.first as Map<String, dynamic>)['id'] as String;
  for (final r in roles) {
    final role = json.decode((await http.get(Uri.parse('$kc/admin/realms/$realm/roles/$r'), headers: h)).body);
    final m = await http.post(Uri.parse('$kc/admin/realms/$realm/users/$id/role-mappings/realm'), headers: h, body: json.encode([role]));
    expect(m.statusCode, 204);
  }
  return TestUser(id, name, phone, password, otpSecret);
}

Future<void> deleteUser(TestUser u) async =>
    http.delete(Uri.parse('$kc/admin/realms/$realm/users/${u.id}'), headers: {'Authorization': 'Bearer ${await adminToken()}'});
