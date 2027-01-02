import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_identity/zangar_identity.dart';

const issuer = 'https://idp.test/realms/zangar-dev';

String b64(Object o) => base64Url.encode(utf8.encode(json.encode(o))).replaceAll('=', '');
String jwt(Map<String, dynamic> claims) => '${b64({'alg': 'none'})}.${b64(claims)}.sig';

/// Fake system browser. [pending] lets a test keep the browser "open"; the captured URL is what the SDK built.
class FakeBrowser implements AuthBrowser {
  Completer<Uri?>? pending;
  Uri? lastUrl;
  String? lastScheme;
  int calls = 0;
  bool autoComplete = true;
  bool cancel = false;

  @override
  Future<Uri?> authorize(Uri url, String scheme) {
    calls++;
    lastUrl = url;
    lastScheme = scheme;
    if (!autoComplete) return (pending = Completer<Uri?>()).future;
    return Future.value(cancel ? null : callbackFor(url));
  }

  Uri callbackFor(Uri url, {String? error}) {
    final q = url.queryParameters;
    final redirect = Uri.parse(q['redirect_uri']!);
    return redirect.replace(queryParameters: error != null ? {'error': error, 'state': q['state']!} : {'code': 'c1', 'state': q['state']!});
  }
}

/// Fake Identity: discovery probe + token/logout endpoints. Echoes the nonce of the last authorization URL into the ID token.
class FakeIdp {
  FakeIdp(this.browser);

  final FakeBrowser browser;
  final requests = <String>[];
  final tokenBodies = <Map<String, String>>[];
  int refreshCount = 0;
  int logoutCount = 0;
  int refreshStatus = 200;
  Completer<void>? probeGate; // hold the discovery answer to simulate a sleeping Render instance
  int probeStatus = 200;

  // Native phone sign-in (zangar-native-auth), answered like the real server.
  bool nativeEnabled = true;
  String nativeCode = '123456';
  int nativeResendAfter = 60;
  int nativeRequestStatus = 200; // != 200: the request step answers with this status
  String nativeRequestError = 'rate_limited';
  int nativeVerifyStatus = 0; // != 0: the verify step answers with this status (+ nativeVerifyError)
  String nativeVerifyError = 'invalid';
  final nativeRequests = <Map<String, dynamic>>[];
  final nativeVerifies = <Map<String, dynamic>>[];
  String? _nativeNonce;
  String? _nativeState;
  bool _nativeVerified = false;

  http.Client get client => MockClient((r) async {
        requests.add('${r.method} ${r.url.path}');
        if (r.url.path.endsWith('/.well-known/openid-configuration')) {
          if (probeGate != null) await probeGate!.future;
          return http.Response('{}', probeStatus);
        }
        if (r.url.path.contains('/zangar-native-auth/otp/')) {
          if (!nativeEnabled) return http.Response('{"error":"not_found"}', 404);
          final b = json.decode(r.body) as Map<String, dynamic>;
          if (r.url.path.endsWith('/request')) {
            nativeRequests.add(b);
            if (nativeRequestStatus != 200) return http.Response(json.encode({'error': nativeRequestError}), nativeRequestStatus);
            _nativeNonce = b['nonce'] as String;
            _nativeState = b['state'] as String;
            return http.Response(json.encode({'txn': 'T' * 43, 'code_length': 6, 'expires_in': 120, 'resend_after': nativeResendAfter}), 200);
          }
          nativeVerifies.add(b);
          if (nativeVerifyStatus != 0) return http.Response(json.encode({'error': nativeVerifyError}), nativeVerifyStatus);
          if (b['code'] != nativeCode) return http.Response('{"error":"invalid"}', 401);
          _nativeVerified = true;
          return http.Response(json.encode({'code': 'native-code', 'state': _nativeState, 'iss': issuer, 'session_state': 's'}), 200);
        }
        final body = r.bodyFields;
        if (r.url.path.endsWith('/logout')) {
          logoutCount++;
          return http.Response('', 204);
        }
        tokenBodies.add(body);
        if (body['grant_type'] == 'authorization_code') {
          final nonce = _nativeVerified ? _nativeNonce : browser.lastUrl!.queryParameters['nonce'];
          _nativeVerified = false;
          return http.Response(_tokens(nonce: nonce), 200);
        }
        refreshCount++;
        if (refreshStatus != 200) return http.Response('{"error":"invalid_grant"}', refreshStatus);
        return http.Response(_tokens(), 200);
      });

  String _tokens({String? nonce}) => json.encode({
        'access_token': 'access-${requests.length}',
        'refresh_token': 'refresh-${requests.length}',
        'expires_in': 300,
        'id_token': jwt({'iss': issuer, 'aud': 'zangar-client', 'nonce': nonce ?? 'n/a'}),
      });
}

class Harness {
  Harness({SecureStore? store, ColdStartPolicy? policy, this.clock}) : store = store ?? InMemoryStore() {
    idp = FakeIdp(browser);
    rebuild(policy: policy);
  }

  final SecureStore store;
  /// Optional fake clock shared by the SDK and the controller (resend countdown). Null: real time.
  DateTime Function()? clock;
  final browser = FakeBrowser();
  late final FakeIdp idp;
  late IdentitySession session;
  late AuthController controller;

  /// A fresh controller and SDK session over the SAME store: what a cold start of the app does.
  void rebuild({ColdStartPolicy? policy}) {
    session = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.client, issuer: issuer),
      store: store,
      browser: browser,
      httpClient: idp.client,
      now: clock == null ? null : () => clock!(),
    );
    controller = AuthController(
      now: clock,
      session: session,
      warmUp: IdentityWarmUp(
        probe: Uri.parse('$issuer/.well-known/openid-configuration'),
        httpClient: idp.client,
        policy: policy ?? const ColdStartPolicy(),
      ),
    );
  }
}

/// Types the number, taps "Получить код", types the SMS code and confirms: the whole native sign-in through the real screens.
Future<void> nativeSignIn(WidgetTester t, {String phone = '701 999 00 01', String code = '123456'}) async {
  // Guest Mode: a signed-out app lands on the shell; reach the phone form through the guest profile.
  if (find.byKey(const Key('phone-field')).evaluate().isEmpty) {
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    final scrollable = find.descendant(of: find.byKey(const Key('guest-profile')), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('guest-login')), 200, scrollable: scrollable);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('guest-login')));
    await t.pumpAndSettle();
  }
  await t.ensureVisible(find.byKey(const Key('phone-field')));
  await t.enterText(find.byKey(const Key('phone-field')), phone);
  await t.pump();
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(const Key('sign-in')));
  await t.tap(find.byKey(const Key('sign-in')));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(const Key('code-field')));
  await t.enterText(find.byKey(const Key('code-field')), code);
  await t.pump();
  await t.ensureVisible(find.byKey(const Key('confirm')));
  await t.tap(find.byKey(const Key('confirm')));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await t.pumpAndSettle();
}
