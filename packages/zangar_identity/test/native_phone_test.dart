import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'helpers.dart';

/// Server stand-in for `zangar-native-auth`: records JSON bodies, answers like the real endpoints, and issues tokens at /token.
class FakeNative {
  final calls = <String>[];
  final bodies = <Map<String, dynamic>>[];
  final tokenForms = <Map<String, String>>[];
  int requestStatus = 200;
  Map<String, Object?> requestExtra = {};
  int verifyStatus = 200;
  String verifyError = 'invalid';
  String? stateOverride;
  String? issOverride;
  String? nonceOverride;
  late String nonce;
  late String state;
  bool offline = false;

  MockClient get client => MockClient((r) async {
        if (offline) throw http.ClientException('no route');
        calls.add('${r.method} ${r.url.path}');
        if (r.url.path.endsWith('/zangar-native-auth/otp/request')) {
          final b = json.decode(r.body) as Map<String, dynamic>;
          bodies.add(b);
          nonce = b['nonce'] as String;
          state = b['state'] as String;
          if (requestStatus != 200)
            return http.Response(
                json.encode({
                  'error':
                      requestStatus == 400 ? 'invalid_phone' : 'rate_limited'
                }),
                requestStatus);
          return http.Response(
              json.encode({
                'txn': 'T' * 43,
                'code_length': 6,
                'expires_in': 120,
                'resend_after': 60,
                ...requestExtra
              }),
              200);
        }
        if (r.url.path.endsWith('/zangar-native-auth/otp/verify')) {
          bodies.add(json.decode(r.body) as Map<String, dynamic>);
          if (verifyStatus != 200)
            return http.Response(
                json.encode({'error': verifyError}), verifyStatus);
          return http.Response(
              json.encode({
                'code': 'ac1',
                'state': stateOverride ?? state,
                'iss': issOverride ?? issuer,
                'session_state': 's'
              }),
              200);
        }
        if (r.url.path.endsWith('/token')) {
          tokenForms.add(r.bodyFields);
          return http.Response(
              json.encode({
                'access_token': 'a1',
                'refresh_token': 'r1',
                'expires_in': 300,
                'id_token': jwt({
                  'iss': issuer,
                  'aud': 'zangar-client',
                  'nonce': nonceOverride ?? nonce
                }),
              }),
              200);
        }
        return http.Response('nope', 404);
      });
}

class NoBrowser implements AuthBrowser {
  int calls = 0;
  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    calls++;
    return null;
  }
}

IdentitySession make(FakeNative n,
        {IdentityApp app = IdentityApp.client,
        NoBrowser? browser,
        InMemoryStore? store}) =>
    IdentitySession(
        config: IdentityConfig.forApp(app, issuer: issuer),
        store: store ?? InMemoryStore(),
        browser: browser ?? NoBrowser(),
        httpClient: n.client);

Future<NativeSignInException> failing(Future<void> Function() f) async {
  try {
    await f();
  } on NativeSignInException catch (e) {
    return e;
  }
  fail('expected NativeSignInException');
}

void main() {
  test(
      'request -> verify -> standard token exchange: PKCE binds the code, session stored, no browser, no secret',
      () async {
    final n = FakeNative();
    final b = NoBrowser();
    final store = InMemoryStore();
    final s = make(n, browser: b, store: store);
    final ch = await s.requestPhoneCode('+77010000001');
    expect(ch.txn, 'T' * 43);
    expect((ch.codeLength, ch.resendAfter, ch.expiresIn, ch.cooldown),
        (6, const Duration(seconds: 60), const Duration(seconds: 120), false));
    final req = n.bodies.first;
    expect(req['client_id'], 'zangar-client');
    expect(req['redirect_uri'], 'zangar://callback');
    expect(req['code_challenge'], pkceChallenge(ch.pkce.verifier));
    expect(req.containsKey('client_secret'), isFalse);

    await s.verifyPhoneCode(ch, '123456');
    expect(n.bodies.last, {'txn': 'T' * 43, 'code': '123456'});
    final form = n.tokenForms.single;
    expect(form['grant_type'], 'authorization_code');
    expect(form['code'], 'ac1');
    expect(form['redirect_uri'], 'zangar://callback');
    expect(pkceChallenge(form['code_verifier']!), req['code_challenge']);
    expect(s.state, AuthState.authenticated);
    expect(await s.accessToken(), 'a1');
    expect(await store.read('zangar.identity.session'), isNotNull);
    expect(b.calls, 0, reason: 'the native flow never opens a browser');
  });

  test('the cooldown notice is surfaced and resendAt follows the server value',
      () async {
    final n = FakeNative()
      ..requestExtra = {'notice': 'cooldown', 'resend_after': 17};
    final t0 = DateTime.utc(2026, 12, 5, 10);
    final s = IdentitySession(
        config: IdentityConfig.forApp(IdentityApp.client, issuer: issuer),
        store: InMemoryStore(),
        browser: NoBrowser(),
        httpClient: n.client,
        now: () => t0);
    final ch = await s.requestPhoneCode('+77010000001');
    expect(ch.cooldown, isTrue);
    expect(ch.resendAt, t0.add(const Duration(seconds: 17)));
  });

  test('every ZANGAR app sends its own client id and redirect; the server gates each client', () async {
    for (final app in IdentityApp.values) {
      final n = FakeNative();
      final s = make(n, app: app);
      final ch = await s.requestPhoneCode('+77010000001');
      expect(ch.txn, isNotEmpty);
      expect(n.bodies.single['client_id'], app.clientId);
      expect(n.bodies.single['redirect_uri'], startsWith('${app.redirectScheme}:'));
    }
  });

  test('server answers map to precise errors and nothing is stored', () async {
    final cases = <(int, String, NativeSignInError)>[
      (401, 'invalid', NativeSignInError.invalidCode),
      (410, 'expired', NativeSignInError.expired),
      (429, 'too_many_attempts', NativeSignInError.tooManyAttempts),
      (409, 'use_browser', NativeSignInError.useBrowser),
      (404, 'x', NativeSignInError.unavailable),
      (500, 'x', NativeSignInError.network),
    ];
    for (final (status, err, kind) in cases) {
      final n = FakeNative();
      final store = InMemoryStore();
      final s = make(n, store: store);
      final ch = await s.requestPhoneCode('+77010000001');
      n.verifyStatus = status;
      n.verifyError = err;
      final e = await failing(() => s.verifyPhoneCode(ch, '000000'));
      expect(e.kind, kind, reason: '$status $err');
      expect(n.tokenForms, isEmpty, reason: 'no token request after a refusal');
      expect(await store.read('zangar.identity.session'), isNull);
      expect(s.state, isNot(AuthState.authenticated));
    }
    final n = FakeNative()..requestStatus = 400;
    expect((await failing(() => make(n).requestPhoneCode('12'))).kind,
        NativeSignInError.invalidPhone);
    final r = FakeNative()..requestStatus = 429;
    expect((await failing(() => make(r).requestPhoneCode('+77010000001'))).kind,
        NativeSignInError.rateLimited);
    // An unmapped status keeps its status and short error code in the diagnostic detail.
    final bad = FakeNative()..requestStatus = 502;
    final e502 = await failing(() => make(bad).requestPhoneCode('+77010000001'));
    expect(e502.kind, NativeSignInError.network);
    expect(e502.detail, 'status 502 rate_limited');
    final malformed = FakeNative()..requestExtra = {'code_length': '6'};
    final eMal = await failing(() => make(malformed).requestPhoneCode('+77010000001'));
    expect(eMal.kind, NativeSignInError.network);
    expect(eMal.detail, contains('code_length=String'));
    expect(eMal.detail, isNot(contains('TTTT')), reason: 'the txn value must never be logged');
    final o = FakeNative()..offline = true;
    expect((await failing(() => make(o).requestPhoneCode('+77010000001'))).kind,
        NativeSignInError.network);
  });

  test('browser fallback is advised only for unavailable and use_browser', () {
    expect(NativeSignInException(NativeSignInError.unavailable).needsBrowser,
        isTrue);
    expect(NativeSignInException(NativeSignInError.useBrowser).needsBrowser,
        isTrue);
    expect(NativeSignInException(NativeSignInError.invalidCode).needsBrowser,
        isFalse);
    expect(
        NativeSignInException(NativeSignInError.network).needsBrowser, isFalse);
  });

  test('a wrong state, issuer or nonce fails closed and stores nothing',
      () async {
    for (final mutate in <void Function(FakeNative)>[
      (n) => n.stateOverride = 'other',
      (n) => n.issOverride = 'https://evil.example/realms/x',
      (n) => n.nonceOverride = 'other',
    ]) {
      final n = FakeNative();
      final store = InMemoryStore();
      final s = make(n, store: store);
      final ch = await s.requestPhoneCode('+77010000001');
      mutate(n);
      await expectLater(s.verifyPhoneCode(ch, '123456'),
          throwsA(isA<LoginFailedException>()));
      expect(await store.read('zangar.identity.session'), isNull);
      expect(s.state, isNot(AuthState.authenticated));
    }
  });

  test(
      'a new request makes new PKCE material; an old challenge cannot complete a newer attempt',
      () async {
    final n = FakeNative();
    final s = make(n);
    final a = await s.requestPhoneCode('+77010000001');
    final b = await s.requestPhoneCode('+77010000001');
    expect(a.pkce.verifier, isNot(b.pkce.verifier));
    expect(a.pkce.state, isNot(b.pkce.state));
    // the fake server remembers the LAST state: the older challenge's state no longer matches the answer
    await expectLater(
        s.verifyPhoneCode(a, '123456'), throwsA(isA<LoginFailedException>()));
    await s.verifyPhoneCode(b, '123456');
    expect(s.state, AuthState.authenticated);
  });

  test('every code request, a resend included, carries the current app language; an unknown one is left out', () async {
    final n = FakeNative();
    String? language;
    final s = make(n)..language = () => language;
    for (final code in ['ru', 'kk', 'en']) {
      language = code;
      await s.requestPhoneCode('+77010000001');
      expect(n.bodies.last['ui_locales'], code);
    }
    for (final code in [null, 'de']) {
      language = code;
      await s.requestPhoneCode('+77010000001');
      expect(n.bodies.last.containsKey('ui_locales'), isFalse);
    }
    await make(n).requestPhoneCode('+77010000001');
    expect(n.bodies.last.containsKey('ui_locales'), isFalse);
  });
}
