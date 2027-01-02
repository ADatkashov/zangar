import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'helpers.dart';

void main() {
  test('an answer later than the caller waited is still stored: the rotated refresh token is not lost', () async {
    final idp = FakeIdp();
    final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
    final store = InMemoryStore();
    Completer<void>? held;
    final s = IdentitySession(
      config: cfg,
      store: store,
      browser: FakeBrowser((url) {
        idp.nonce = url.queryParameters['nonce']!;
        return Uri.parse('${cfg.redirectUri}?code=abc&state=${url.queryParameters['state']}');
      }),
      httpClient: MockClient((request) async {
        await held?.future;
        return http.Response.fromStream(await idp.client.send(http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = request.body));
      }),
      tokenTimeout: const Duration(milliseconds: 100),
    );
    await s.login();
    final before = await store.read('zangar.identity.session');
    held = Completer<void>();

    await expectLater(s.accessToken(forceRefresh: true), throwsA(isA<IdentityNetworkException>()));
    held.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(await store.read('zangar.identity.session'), isNot(before));
    expect(s.state, AuthState.authenticated);
  });

  test('a stalled refresh fails for every waiting caller and the next one tries again', () async {
    final idp = FakeIdp();
    final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);
    var stalled = false;
    final s = IdentitySession(
      config: cfg,
      store: InMemoryStore(),
      browser: FakeBrowser((url) {
        idp.nonce = url.queryParameters['nonce']!;
        return Uri.parse('${cfg.redirectUri}?code=abc&state=${url.queryParameters['state']}');
      }),
      httpClient: MockClient((request) async {
        if (stalled) return Completer<http.Response>().future;
        return http.Response.fromStream(await idp.client.send(http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = request.body));
      }),
      tokenTimeout: const Duration(milliseconds: 50),
    );
    await s.login();
    stalled = true;

    // Both handlers are attached before either call fails.
    await Future.wait([
      for (var i = 0; i < 2; i++) expectLater(s.accessToken(forceRefresh: true), throwsA(isA<IdentityNetworkException>())),
    ]);
    expect(s.state, AuthState.authenticated, reason: 'a network failure keeps the session');

    stalled = false;
    await Future<void>.delayed(const Duration(milliseconds: 250)); // the stuck request is abandoned
    expect(await s.accessToken(forceRefresh: true), isNotEmpty);
  });
}
