import 'dart:async';
import 'dart:convert';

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

  http.Client get client => MockClient((r) async {
        requests.add('${r.method} ${r.url.path}');
        if (r.url.path.endsWith('/.well-known/openid-configuration')) {
          if (probeGate != null) await probeGate!.future;
          return http.Response('{}', probeStatus);
        }
        final body = r.bodyFields;
        if (r.url.path.endsWith('/logout')) {
          logoutCount++;
          return http.Response('', 204);
        }
        tokenBodies.add(body);
        if (body['grant_type'] == 'authorization_code') {
          final nonce = browser.lastUrl!.queryParameters['nonce'];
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
  Harness({SecureStore? store, ColdStartPolicy? policy}) : store = store ?? InMemoryStore() {
    idp = FakeIdp(browser);
    rebuild(policy: policy);
  }

  final SecureStore store;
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
    );
    controller = AuthController(
      session: session,
      warmUp: IdentityWarmUp(
        probe: Uri.parse('$issuer/.well-known/openid-configuration'),
        httpClient: idp.client,
        policy: policy ?? const ColdStartPolicy(),
      ),
    );
  }
}
