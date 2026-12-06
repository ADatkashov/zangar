@TestOn('vm')
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

// Runs against the LOCAL Keycloak stack, which has ZANGAR_NATIVE_OTP=1 (local compose only). Skipped when KC_URL is not set.
// The REAL Dart client talks to the REAL native endpoints: the wire format, the PKCE-bound code, the ordinary token exchange.

class NeverBrowser implements AuthBrowser {
  int calls = 0;
  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    calls++;
    return null;
  }
}

void main() {
  final skip = kc == null
      ? 'set KC_URL, KC_ADMIN_USER, KC_ADMIN_PASSWORD (local Keycloak stack)'
      : null;

  IdentitySession session(IdentityApp app, NeverBrowser b, CountingClient c) =>
      IdentitySession(
          config: IdentityConfig.forApp(app, issuer: '$kc/realms/$realm'),
          store: InMemoryStore(),
          browser: b,
          httpClient: c);

  test(
      'native phone sign-in with the real client: SMS code -> standard tokens, no browser, refresh and logout work',
      () async {
    final user = await createUser(roles: ['consumer']);
    final b = NeverBrowser();
    final counting = CountingClient(http.Client());
    final s = session(IdentityApp.client, b, counting);
    try {
      final ch = await s.requestPhoneCode(user.phone);
      expect(ch.codeLength, 6);
      expect(ch.resendAfter, greaterThan(Duration.zero));

      // wrong code first: the attempt stays alive
      try {
        await s.verifyPhoneCode(ch, '000000');
        fail('a wrong code must not sign in');
      } on NativeSignInException catch (e) {
        expect(e.kind, NativeSignInError.invalidCode);
      }
      expect(s.state, isNot(AuthState.authenticated));

      await s.verifyPhoneCode(ch, await lastSmsCode(user.phone, adminToken));
      expect(s.state, AuthState.authenticated);
      expect(counting.grants['authorization_code'], 1);
      expect(b.calls, 0, reason: 'the native flow never opens a browser');

      final claims = unverifiedClaims(await s.accessToken());
      expect(claims['azp'], 'zangar-client');
      expect(claims['roles'], contains('consumer'));

      final before = await s.accessToken();
      expect(await s.accessToken(forceRefresh: true), isNot(before));

      await s.logout();
      expect(s.state, AuthState.unauthenticated);
    } finally {
      await http.delete(Uri.parse('$kc/admin/realms/$realm/users/${user.id}'),
          headers: {'Authorization': 'Bearer ${await adminToken()}'});
    }
  }, skip: skip, timeout: const Timeout(Duration(minutes: 2)));

  test(
      'the native endpoints exist for business and pro (role-gated on the server) and not for control outside the DEV exception',
      () async {
    for (final app in IdentityApp.values.where((a) => a != IdentityApp.client)) {
      // Calls the endpoint directly with that client id; the SDK would send exactly this request.
      final r = await http.post(
          Uri.parse('$kc/realms/$realm/zangar-native-auth/otp/request'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'client_id': app.clientId,
            'redirect_uri': '${app.redirectScheme}://callback',
            'phone': '+77010000000',
            'code_challenge': 'x' * 43,
            'state': 's',
            'nonce': 'n',
            'scope': 'openid',
          }));
      // business / pro: the endpoint answers (an unknown number gets the same answer as any other, no account is created);
      // control: native sign-in is declared only in the DEV environment, the local realm keeps password + TOTP in the browser.
      expect(r.statusCode, app == IdentityApp.control ? 404 : 200,
          reason: app.clientId);
    }
  }, skip: skip);
}
