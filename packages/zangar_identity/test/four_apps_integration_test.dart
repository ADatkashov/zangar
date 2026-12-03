@TestOn('vm')
library;

import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

// SDK harness for the four ZANGAR apps against the LOCAL Keycloak stack: every app signs in with its OWN client, role isolation holds,
// a cold start restores the stored session, logout kills the refresh token. Skipped when KC_URL is not set.
// Random per run (like the Python tests): no TOTP seed literal lives in the repository.
final otpSecret = List.generate(10, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join();

IdentityConfig cfg(IdentityApp app) => IdentityConfig.forApp(app, issuer: '$kc/realms/$realm');

List<dynamic> asList(Object? v) => v is List ? v : <dynamic>[];

void main() {
  final skip = kc == null ? 'set KC_URL, KC_ADMIN_USER, KC_ADMIN_PASSWORD (local Keycloak stack)' : null;
  const timeout = Timeout(Duration(minutes: 2));

  for (final app in [IdentityApp.client, IdentityApp.business, IdentityApp.pro]) {
    final role = {IdentityApp.client: 'consumer', IdentityApp.business: 'business', IdentityApp.pro: 'pro'}[app]!;
    test('${app.clientId}: phone OTP sign-in with the $role role, own client, own audience; cold start restores; logout revokes', () async {
      final u = await createUser(roles: [role]);
      final store = InMemoryStore();
      try {
        final session = IdentitySession(config: cfg(app), store: store, browser: HeadlessBrowser(u.phone, adminToken));
        await session.login();
        expect(session.state, AuthState.authenticated);
        final claims = unverifiedClaims(await session.accessToken());
        expect(asList(claims['roles']), contains(role));
        expect(asList(claims['roles']), isNot(contains('control')), reason: 'no app ever sees a role it was not given');
        expect(claims['azp'], app.clientId);
        expect(claims.containsKey('phone_number'), isFalse, reason: 'no personal data in tokens');

        // Cold start: a brand-new session object over the same secure store restores without the network and refreshes.
        final cold = IdentitySession(config: cfg(app), store: store, browser: HeadlessBrowser(u.phone, adminToken));
        expect(await cold.restore(), isTrue);
        final refreshed = await cold.accessToken(forceRefresh: true);
        expect(refreshed, isNotEmpty);

        // The first process still holds the OLD refresh token (rotated away): it must not be accepted any more.
        await expectLater(session.accessToken(forceRefresh: true), throwsA(isA<SessionExpiredException>()));

        await cold.logout();
        expect(cold.state, AuthState.unauthenticated);
        final again = IdentitySession(config: cfg(app), store: store, browser: HeadlessBrowser(u.phone, adminToken));
        expect(await again.restore(), isFalse, reason: 'logout clears the secure store');
      } finally {
        await deleteUser(u);
      }
    }, skip: skip, timeout: timeout);
  }

  test('zangar-control: password + authenticator code, control API audience, never for other roles', () async {
    final op = await createUser(roles: ['control'], otpSecret: otpSecret);
    try {
      final session = IdentitySession(config: cfg(IdentityApp.control), store: InMemoryStore(), browser: ControlBrowser(op.name, op.password!, otpSecret));
      await session.login();
      final claims = unverifiedClaims(await session.accessToken());
      expect(asList(claims['roles']), contains('control'));
      expect(claims['azp'], 'zangar-control');
      final aud = claims['aud'];
      expect(aud is List ? aud : [aud], contains('zangar-control-api'));

      // Wrong authenticator code: no session.
      final bad = IdentitySession(config: cfg(IdentityApp.control), store: InMemoryStore(), browser: _WrongOtp(op.name, op.password!, otpSecret));
      await expectLater(bad.login(), throwsA(isA<LoginCancelledException>()));
      expect(bad.state, isNot(AuthState.authenticated));
    } finally {
      await deleteUser(op);
    }
  }, skip: skip, timeout: timeout);

  test('role isolation: a consumer cannot sign in to business, pro or control', () async {
    final consumer = await createUser(roles: ['consumer'], otpSecret: otpSecret);
    try {
      for (final app in [IdentityApp.business, IdentityApp.pro]) {
        final s = IdentitySession(config: cfg(app), store: InMemoryStore(), browser: HeadlessBrowser(consumer.phone, adminToken));
        await expectLater(s.login(), throwsA(anyOf(isA<LoginCancelledException>(), isA<LoginFailedException>())), reason: app.clientId);
        expect(s.state, isNot(AuthState.authenticated), reason: app.clientId);
      }
      final c = IdentitySession(config: cfg(IdentityApp.control), store: InMemoryStore(), browser: ControlBrowser(consumer.name, consumer.password!, otpSecret));
      await expectLater(c.login(), throwsA(anyOf(isA<LoginCancelledException>(), isA<LoginFailedException>())));
      expect(c.state, isNot(AuthState.authenticated));
    } finally {
      await deleteUser(consumer);
    }
  }, skip: skip, timeout: timeout);

  test('a revoked session (forced logout) makes the next refresh fail with SessionExpiredException, not a network error', () async {
    final u = await createUser(roles: ['business']);
    try {
      final s = IdentitySession(config: cfg(IdentityApp.business), store: InMemoryStore(), browser: HeadlessBrowser(u.phone, adminToken));
      await s.login();
      final h = {'Authorization': 'Bearer ${await adminToken()}'};
      final r = await http.post(Uri.parse('$kc/admin/realms/$realm/users/${u.id}/logout'), headers: h);
      expect(r.statusCode, 204);
      await expectLater(s.accessToken(forceRefresh: true), throwsA(isA<SessionExpiredException>()));
      expect(s.state, AuthState.sessionExpired);
    } finally {
      await deleteUser(u);
    }
  }, skip: skip, timeout: timeout);
}

class _WrongOtp extends ControlBrowser {
  _WrongOtp(super.username, super.password, super.otpSecret);
  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    final page = await send('GET', url);
    final afterPw = await send('POST', Uri.parse(action(page.body, 'name="username"')), form: {'username': username, 'password': password});
    final done = await send('POST', Uri.parse(action(afterPw.body, 'name="otp"')), form: {'otp': '000000'});
    final loc = done.headers['location'];
    return loc == null ? null : Uri.parse(loc);
  }
}
