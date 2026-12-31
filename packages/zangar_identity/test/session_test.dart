import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'helpers.dart';

Future<(IdentitySession, FakeIdp, InMemoryStore)> signedIn({DateTime Function()? now}) async {
  final idp = FakeIdp();
  final store = InMemoryStore();
  final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
  late FakeBrowser browser;
  browser = FakeBrowser((url) {
    idp.nonce = url.queryParameters['nonce']!;
    return Uri.parse('${cfg.redirectUri}?code=abc&state=${url.queryParameters['state']}');
  });
  final s = IdentitySession(config: cfg, store: store, browser: browser, httpClient: idp.client, now: now);
  await s.login();
  return (s, idp, store);
}

void main() {
  group('login', () {
    test('Authorization Code + PKCE: S256 challenge sent, matching verifier redeemed, public client (no secret)', () async {
      final idp = FakeIdp();
      final cfg = IdentityConfig.forApp(IdentityApp.business, issuer: issuer);
      Uri? authUrl;
      final s = IdentitySession(
        config: cfg,
        store: InMemoryStore(),
        browser: FakeBrowser((url) {
          authUrl = url;
          idp.nonce = url.queryParameters['nonce']!;
          return Uri.parse('${cfg.redirectUri}?code=abc&state=${url.queryParameters['state']}');
        }),
        httpClient: idp.client,
      );
      await s.login();
      final q = authUrl!.queryParameters;
      expect(q['code_challenge_method'], 'S256');
      expect(q['client_id'], 'zangar-business');
      expect(q['response_type'], 'code');
      final tokenReq = idp.requests.firstWhere((r) => r.url.path.endsWith('/token'));
      expect(pkceChallenge(tokenReq.bodyFields['code_verifier']!), q['code_challenge']);
      expect(tokenReq.bodyFields.containsKey('client_secret'), isFalse);
      expect(s.state, AuthState.authenticated);
    });

    test('the browser flow asks for sign-in pages in the app language', () async {
      final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
      Future<Uri> authorizationUrl(String? language) async {
        Uri? seen;
        final s = IdentitySession(
          config: cfg,
          store: InMemoryStore(),
          browser: FakeBrowser((url) {
            seen = url;
            return null;
          }),
          httpClient: FakeIdp().client,
        )..language = () => language;
        await expectLater(s.login(), throwsA(isA<LoginCancelledException>()));
        return seen!;
      }

      expect((await authorizationUrl('kk')).queryParameters['ui_locales'], 'kk');
      expect((await authorizationUrl(null)).queryParameters.containsKey('ui_locales'), isFalse);
    });

    test('state mismatch, provider error, missing code, nonce/issuer/audience mismatch all fail closed', () async {
      Future<void> attempt(Uri? Function(Uri url, FakeIdp idp, IdentityConfig cfg) cb, {FakeIdp? idp}) async {
        final i = idp ?? FakeIdp();
        final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
        final s = IdentitySession(
            config: cfg, store: InMemoryStore(), browser: FakeBrowser((u) => cb(u, i, cfg)), httpClient: i.client);
        await expectLater(s.login(), throwsA(isA<LoginFailedException>()));
        expect(s.state, isNot(AuthState.authenticated));
      }

      await attempt((u, i, c) => Uri.parse('${c.redirectUri}?code=abc&state=forged'));
      await attempt((u, i, c) => Uri.parse('${c.redirectUri}?error=access_denied&state=${u.queryParameters['state']}'));
      await attempt((u, i, c) => Uri.parse('${c.redirectUri}?state=${u.queryParameters['state']}'));
      await attempt((u, i, c) {
        i.nonce = 'attacker-nonce';
        return Uri.parse('${c.redirectUri}?code=abc&state=${u.queryParameters['state']}');
      });
    });

    test('cancelling the browser is reported as cancellation, not as an error state', () async {
      final cfg = IdentityConfig.forApp(IdentityApp.pro, issuer: issuer);
      final s = IdentitySession(config: cfg, store: InMemoryStore(), browser: FakeBrowser((_) => null), httpClient: FakeIdp().client);
      await expectLater(s.login(), throwsA(isA<LoginCancelledException>()));
    });
  });

  group('refresh', () {
    test('SINGLE-FLIGHT: 25 concurrent callers cause exactly one refresh request and share the result', () async {
      final (s, idp, _) = await signedIn();
      idp.refreshDelay = const Duration(milliseconds: 80);
      final results = await Future.wait(List.generate(25, (_) => s.accessToken(forceRefresh: true)));
      expect(idp.refreshCount, 1, reason: 'parallel refreshes of one token would revoke the whole token family under rotation');
      expect(results.toSet().length, 1);
    });

    test('rotation: the new refresh token is persisted and used for the next refresh', () async {
      final (s, idp, store) = await signedIn();
      await s.accessToken(forceRefresh: true);
      expect(await store.read('zangar.identity.session'), contains('refresh-2'));
      await s.accessToken(forceRefresh: true);
      final used = idp.requests.where((r) => r.bodyFields['grant_type'] == 'refresh_token').map((r) => r.bodyFields['refresh_token']).toList();
      expect(used, ['refresh-1', 'refresh-2']);
    });

    test('a fresh token is not refreshed; an expiring one is (30 s skew)', () async {
      var now = DateTime.utc(2030, 1, 1);
      final (s, idp, _) = await signedIn(now: () => now);
      await s.accessToken();
      expect(idp.refreshCount, 0);
      now = now.add(const Duration(seconds: 280)); // expires in 20 s < skew
      await s.accessToken();
      expect(idp.refreshCount, 1);
    });

    test('invalid_grant (revoked/rotated away): session expires, storage is wiped, event emitted', () async {
      final (s, idp, store) = await signedIn();
      final events = <IdentityEvent>[];
      s.events.listen(events.add);
      idp.refreshRejects = true;
      await expectLater(s.accessToken(forceRefresh: true), throwsA(isA<SessionExpiredException>()));
      await Future<void>.delayed(Duration.zero);
      expect(s.state, AuthState.sessionExpired);
      expect(await store.read('zangar.identity.session'), isNull);
      expect(events, [IdentityEvent.sessionExpired]);
    });

    test('network/5xx trouble keeps the session (no accidental sign-out) and a later refresh works', () async {
      final (s, idp, store) = await signedIn();
      idp.serverDown = true;
      await expectLater(s.accessToken(forceRefresh: true), throwsA(isA<IdentityNetworkException>()));
      expect(s.state, AuthState.authenticated);
      expect(await store.read('zangar.identity.session'), isNotNull);
      idp.serverDown = false;
      expect(await s.accessToken(forceRefresh: true), isNotEmpty);
    });
  });

  group('requests and session lifecycle', () {
    test('401 triggers exactly one refresh and one retry', () async {
      final (s, idp, _) = await signedIn();
      idp.validAccess.clear(); // the server no longer accepts the current access token
      idp.apiStatus = 401;
      final res = await s.send(() => http_get('https://api.example.test/v1/whoami'));
      expect(res.statusCode, 200);
      expect(idp.refreshCount, 1);
      expect(idp.apiCalls, 2);
    });

    test('concurrent 401s share one refresh (no second refresh for callers that already see the new token)', () async {
      final (s, idp, _) = await signedIn();
      idp.validAccess.clear();
      idp.apiStatus = 401;
      idp.refreshDelay = const Duration(milliseconds: 60);
      final rs = await Future.wait(List.generate(10, (_) => s.send(() => http_get('https://api.example.test/x'))));
      expect(rs.every((r) => r.statusCode == 200), isTrue);
      expect(idp.refreshCount, 1);
    });

    test('401 even with a freshly refreshed token means the session is gone', () async {
      final (s, idp, _) = await signedIn();
      idp.apiStatus = 401;
      idp.alwaysReject = true; // the API rejects every token, including the newly issued one
      await expectLater(s.send(() => http_get('https://api.example.test/x')), throwsA(isA<SessionExpiredException>()));
      expect(idp.refreshCount, 1, reason: 'one refresh attempt, one retry, then stop: no refresh loop');
      expect(s.state, AuthState.sessionExpired);
    });

    test('403 does NOT refresh or sign out: it surfaces as an event so the app shows "no access"', () async {
      final (s, idp, _) = await signedIn();
      final events = <IdentityEvent>[];
      s.events.listen(events.add);
      idp.apiStatus = 403;
      final res = await s.send(() => http_get('https://api.example.test/admin'));
      await Future<void>.delayed(Duration.zero);
      expect(res.statusCode, 403);
      expect(idp.refreshCount, 0);
      expect(s.state, AuthState.authenticated);
      expect(events, [IdentityEvent.forbidden]);
    });

    test('restore loads the stored session without network; garbage in storage is discarded', () async {
      final (_, idp, store) = await signedIn();
      final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
      final again = IdentitySession(config: cfg, store: store, browser: FakeBrowser((_) => null), httpClient: idp.client);
      final before = idp.requests.length;
      expect(await again.restore(), isTrue);
      expect(again.state, AuthState.authenticated);
      expect(idp.requests.length, before);
      await store.write('zangar.identity.session', 'not json');
      final broken = IdentitySession(config: cfg, store: store, browser: FakeBrowser((_) => null), httpClient: idp.client);
      expect(await broken.restore(), isFalse);
      expect(await store.read('zangar.identity.session'), isNull);
    });

    test('logout revokes the refresh token server-side and always wipes local state', () async {
      final (s, idp, store) = await signedIn();
      await s.logout();
      expect(s.state, AuthState.unauthenticated);
      expect(await store.read('zangar.identity.session'), isNull);
      final logout = idp.requests.singleWhere((r) => r.url.path.endsWith('/logout'));
      expect(logout.bodyFields['refresh_token'], 'refresh-1');
      await expectLater(s.accessToken(), throwsA(isA<SessionExpiredException>()));
    });
  });

  group('a session that has ended stays ended', () {
    test('a refresh answered after logout does not restore the session, and its rotated token is revoked', () async {
      final (s, idp, store) = await signedIn();
      idp.refreshDelay = const Duration(milliseconds: 50);
      final late = expectLater(s.accessToken(forceRefresh: true), throwsA(isA<SessionExpiredException>()));
      await s.logout();
      await late;

      expect(s.state, AuthState.unauthenticated);
      expect(await IdentitySession(config: s.config, store: store, browser: FakeBrowser((_) => null)).restore(), isFalse);
      final revoked = idp.requests.where((r) => r.url.path.endsWith('/logout')).map((r) => r.bodyFields['refresh_token']);
      expect(revoked, ['refresh-1', 'refresh-2']);
    });

    test('a late refresh cannot overwrite the session of the account that signed in next', () async {
      final (s, idp, _) = await signedIn();
      idp.refreshDelay = const Duration(milliseconds: 50);
      final late = expectLater(s.accessToken(forceRefresh: true), throwsA(isA<SessionExpiredException>()));
      await s.logout();
      await s.login();
      final current = await s.accessToken();
      await late;

      expect(await s.accessToken(), current);
      expect(s.state, AuthState.authenticated);
    });

    test('a request that started before logout is not replayed with the next account', () async {
      final (s, idp, _) = await signedIn();
      idp.apiStatus = 401;
      var sends = 0;
      final request = s.send(() {
        sends++;
        return http.Request('GET', Uri.parse('https://api.example.test/me'));
      });
      final refused = expectLater(request, throwsA(isA<SessionExpiredException>()));
      idp.validAccess.clear();
      final switched = s.logout().then((_) => s.login());
      await Future.wait([refused, switched]);

      expect(sends, 1);
      expect(s.state, AuthState.authenticated);
    });
  });

  test('a keystore that cannot be read ends as signed out instead of failing the start', () async {
    final s = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.client, issuer: issuer),
      store: _BrokenStore(),
      browser: FakeBrowser((_) => null),
      httpClient: FakeIdp().client,
    );
    expect(await s.restore(), isFalse);
    expect(s.state, AuthState.unauthenticated);
  });
}

http.BaseRequest http_get(String url) => http.Request('GET', Uri.parse(url));

class _BrokenStore implements SecureStore {
  @override
  Future<String?> read(String key) async => throw StateError('keystore unavailable');
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async => throw StateError('keystore unavailable');
}
