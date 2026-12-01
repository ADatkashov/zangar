import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

void main() {
  test('S256 challenge matches the RFC 7636 appendix B vector', () {
    expect(pkceChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
  });

  test('verifier, state and nonce are unique, long and url-safe', () {
    final seen = <String>{};
    for (var i = 0; i < 200; i++) {
      final p = PkceSession();
      expect(p.verifier.length, greaterThanOrEqualTo(43));
      expect(p.verifier, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
      expect(seen.add(p.verifier), isTrue);
      expect(seen.add(p.state), isTrue);
      expect(seen.add(p.nonce), isTrue);
    }
  });

  test('each app gets its own client id and redirect scheme; no app shares a client', () {
    final cfgs = IdentityApp.values.map((a) => IdentityConfig.forApp(a, issuer: 'https://id.example.test/realms/zangar-dev')).toList();
    expect({for (final c in cfgs) c.clientId}.length, 4);
    expect({for (final c in cfgs) c.redirectUri}.length, 4);
    expect(cfgs.map((c) => c.clientId), containsAll(['zangar-client', 'zangar-business', 'zangar-pro', 'zangar-control']));
  });

  test('configuration refuses insecure issuers and wildcard redirects', () {
    expect(() => IdentityConfig(issuer: 'http://id.example.test/realms/x', clientId: 'c', redirectUri: 'zangar://callback'), throwsArgumentError);
    expect(() => IdentityConfig(issuer: 'https://id.example.test/realms/x', clientId: 'c', redirectUri: 'zangar://*'), throwsArgumentError);
    IdentityConfig(issuer: 'http://localhost:8180/realms/zangar-local', clientId: 'c', redirectUri: 'zangar://callback'); // local dev is fine
  });
}
