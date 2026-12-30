import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'helpers.dart';

void main() {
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

    final waiting = [s.accessToken(forceRefresh: true), s.accessToken(forceRefresh: true)];
    for (final call in waiting) {
      await expectLater(call, throwsA(isA<IdentityNetworkException>()));
    }
    expect(s.state, AuthState.authenticated, reason: 'a network failure keeps the session');

    stalled = false;
    expect(await s.accessToken(forceRefresh: true), isNotEmpty);
  });
}
