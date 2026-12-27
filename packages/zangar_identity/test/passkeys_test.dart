import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'helpers.dart';

/// Stand-in for the token, logout and `zangar-passkeys` endpoints, with real-shaped access tokens (sub, sid).
class PasskeyIdp {
  final requests = <http.Request>[];
  final loggedOut = <String>[];
  String sub = 'user-1';
  String sid = 'session-app';
  String nonce = '';
  int handoffStatus = 200;
  int listStatus = 200;
  int deleteStatus = 204;
  bool handoffSession = true;

  /// How many DELETEs answer `reauth_required` first.
  int staleDeletes = 0;
  List<Map<String, Object>> keys = [];

  MockClient get client => MockClient((req) async {
        requests.add(req);
        final path = req.url.path;
        if (path.endsWith('/token')) {
          return http.Response(
              json.encode({
                'access_token': jwt({'sub': sub, 'sid': sid, if (sid != 'session-app' && handoffSession) 'zangar_handoff': true}),
                'refresh_token': 'refresh-$sid',
                'expires_in': 300,
                'id_token': jwt({'iss': issuer, 'aud': 'zangar-client', 'nonce': nonce}),
              }),
              200);
        }
        if (path.endsWith('/logout')) {
          loggedOut.add(req.bodyFields['refresh_token']!);
          return http.Response('', 204);
        }
        if (path.endsWith('/handoff')) {
          return http.Response(handoffStatus == 200 ? '{"ticket":"t-1","expires_in":60}' : '{"error":"reauth_required"}', handoffStatus);
        }
        if (path.endsWith('/credentials')) return http.Response(json.encode(keys), listStatus);
        if (req.method == 'DELETE') {
          if (staleDeletes > 0) {
            staleDeletes--;
            return http.Response('{"error":"reauth_required"}', 409);
          }
          return http.Response('', deleteStatus);
        }
        return http.Response('not found', 404);
      });
}

void main() {
  late PasskeyIdp idp;
  late InMemoryStore store;
  late FakeBrowser browser;
  late IdentitySession s;
  final cfg = IdentityConfig.forApp(IdentityApp.client, issuer: issuer);

  Uri back(Uri url, [String status = '']) =>
      Uri.parse('${cfg.redirectUri}?code=c&state=${url.queryParameters['state']}${status.isEmpty ? '' : '&kc_action_status=$status'}');

  setUp(() async {
    idp = PasskeyIdp();
    store = InMemoryStore();
    browser = FakeBrowser((url) {
      idp.nonce = url.queryParameters['nonce']!;
      return back(url);
    });
    s = IdentitySession(config: cfg, store: store, browser: browser, httpClient: idp.client);
    await s.login();
  });

  /// The browser answers the registration with [status], in a server session of its own.
  void browserRegisters(String status, {String sub = 'user-1', String sid = 'session-browser'}) {
    browser.onAuthorize = (url) {
      idp
        ..nonce = url.queryParameters['nonce']!
        ..sub = sub
        ..sid = sid;
      return back(url, status);
    };
  }

  test('passkey sign-in asks the server to go straight to the passkey', () async {
    await s.loginWithPasskey();
    expect(browser.lastUrl!.queryParameters['zangar_passkey'], '1');
    expect(browser.lastUrl!.queryParameters['code_challenge_method'], 'S256');
    expect(s.state, AuthState.authenticated);
  });

  test('registration carries a one-time ticket, keeps the app session and ends the browser one', () async {
    final before = await s.accessToken();
    browserRegisters('success');
    expect(await s.addPasskey(), PasskeyRegistration.registered);
    final q = browser.lastUrl!.queryParameters;
    expect(q['zangar_handoff'], 't-1');
    expect(q['kc_action'], 'webauthn-register-passwordless');
    expect(q.containsKey('prompt'), isFalse);
    final handoff = idp.requests.firstWhere((r) => r.url.path.endsWith('/handoff'));
    expect((json.decode(handoff.body) as Map)['code_challenge'], q['code_challenge']);
    expect(handoff.headers['Authorization'], 'Bearer $before');
    expect(await s.accessToken(), before);
    expect(idp.loggedOut, ['refresh-session-browser']);
  });

  test('an old sign-in re-authenticates in the browser instead of trusting its cookie', () async {
    idp.handoffStatus = 409;
    browserRegisters('success');
    expect(await s.addPasskey(), PasskeyRegistration.registered);
    expect(browser.lastUrl!.queryParameters['prompt'], 'login');
    expect(browser.lastUrl!.queryParameters.containsKey('zangar_handoff'), isFalse);
  });

  test('cancelled, failed, closed and wrong-account registrations are not reported as success', () async {
    browserRegisters('cancelled');
    expect(await s.addPasskey(), PasskeyRegistration.cancelled);
    idp.sub = 'user-1';
    browserRegisters('error');
    expect(await s.addPasskey(), PasskeyRegistration.failed);
    browserRegisters('success', sub: 'someone-else');
    idp.sub = 'user-1';
    expect(await s.addPasskey(), PasskeyRegistration.failed);
    browser.onAuthorize = (_) => null;
    expect(await s.addPasskey(), PasskeyRegistration.cancelled);
    expect(s.userId, 'user-1');
    expect(s.state, AuthState.authenticated);
  });

  test('the same server session is never logged out', () async {
    browserRegisters('success', sid: 'session-app');
    expect(await s.addPasskey(), PasskeyRegistration.registered);
    expect(idp.loggedOut, isEmpty);
  });

  test('an SSO session the browser already had is left alone after a registration', () async {
    idp.handoffSession = false;
    browserRegisters('success');
    expect(await s.addPasskey(), PasskeyRegistration.registered);
    expect(idp.loggedOut, isEmpty);
  });

  test('deleting after an old sign-in asks for the passkey or SMS again and uses that proof once', () async {
    final before = await s.accessToken();
    idp.staleDeletes = 1;
    browserRegisters('');
    expect(await s.deletePasskey('k1'), isTrue);
    final q = browser.lastUrl!.queryParameters;
    expect(q['prompt'], 'login');
    expect(q['zangar_passkey'], '1');
    final deletes = idp.requests.where((r) => r.method == 'DELETE').toList();
    expect(deletes, hasLength(2));
    expect(deletes.last.headers['Authorization'], isNot('Bearer $before'));
    expect(idp.loggedOut, ['refresh-session-browser']);
    expect(await s.accessToken(), before);
  });

  test('closing the re-authentication or signing in as someone else deletes nothing', () async {
    idp.staleDeletes = 1;
    browser.onAuthorize = (_) => null;
    expect(await s.deletePasskey('k1'), isFalse);
    idp.staleDeletes = 1;
    browserRegisters('', sub: 'someone-else');
    await expectLater(s.deletePasskey('k1'), throwsA(isA<PasskeyException>()));
    expect(idp.requests.where((r) => r.method == 'DELETE'), hasLength(2)); // only the two refused attempts
    expect(idp.loggedOut, ['refresh-session-browser']);
    expect(s.userId, 'user-1');
  });

  test('list, delete and the server saying the feature is off', () async {
    idp.keys = [
      {'id': 'k1', 'label': 'Pixel 7', 'created_at': 1000}
    ];
    final keys = await s.listPasskeys();
    expect(keys.single.label, 'Pixel 7');
    expect(keys.single.createdAt, DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true));
    await s.deletePasskey('k1');
    idp.deleteStatus = 404; // already gone
    await s.deletePasskey('k1');
    idp.deleteStatus = 500;
    await expectLater(s.deletePasskey('k1'), throwsA(isA<PasskeyException>()));
    idp.listStatus = 404;
    await expectLater(s.listPasskeys(), throwsA(isA<PasskeyException>().having((e) => e.failure, 'failure', PasskeyFailure.unavailable)));
    expect(await s.shouldOfferPasskey(), isFalse);
  });

  test('the offer is made once per account and only without a passkey', () async {
    expect(await s.shouldOfferPasskey(), isTrue);
    idp.keys = [
      {'id': 'k1', 'label': 'x'}
    ];
    expect(await s.shouldOfferPasskey(), isFalse);
    idp.keys = [];
    await s.markPasskeyOffered();
    expect(await s.shouldOfferPasskey(), isFalse);
    await s.logout();
    expect(await s.shouldOfferPasskey(), isFalse); // signed out
    await s.login();
    expect(await s.shouldOfferPasskey(), isFalse); // the mark survives sign-out
  });
}
