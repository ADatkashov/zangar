@TestOn('vm')
library;

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

// Runs against the LOCAL Keycloak stack (platform/identity/scripts/local-up.sh). Skipped when KC_URL is not set.

void main() {
  final skip = kc == null ? 'set KC_URL, KC_ADMIN_USER, KC_ADMIN_PASSWORD (local Keycloak stack)' : null;

  test('real login (PKCE S256, state, nonce, phone OTP) and 25 concurrent refreshes make ONE token request and keep the token family alive', () async {
    final user = await createUser();
    final (id, phone) = (user.id, user.phone);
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
