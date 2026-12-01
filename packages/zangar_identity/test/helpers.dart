import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zangar_identity/zangar_identity.dart';

const issuer = 'https://id.example.test/realms/zangar-test';

String b64(Object o) => base64Url.encode(utf8.encode(json.encode(o))).replaceAll('=', '');
String jwt(Map<String, Object?> claims) => '${b64({'alg': 'RS256'})}.${b64(claims)}.sig';

class FakeBrowser implements AuthBrowser {
  FakeBrowser(this.onAuthorize);
  Uri? Function(Uri url) onAuthorize;
  Uri? lastUrl;
  @override
  Future<Uri?> authorize(Uri url, String scheme) async {
    lastUrl = url;
    return onAuthorize(url);
  }
}

/// Provider stand-in that records every request and answers token endpoint calls.
class FakeIdp {
  final requests = <http.Request>[];
  int refreshCount = 0;
  String? lastCode;
  String? expectedVerifierChallenge;
  late String nonce;
  bool refreshRejects = false;
  bool serverDown = false;
  bool alwaysReject = false;
  Duration refreshDelay = Duration.zero;
  int apiStatus = 200;
  int apiCalls = 0;
  int issued = 0;
  final validAccess = <String>{};

  MockClient get client => MockClient((req) async {
        requests.add(req);
        if (req.url.path.endsWith('/token')) {
          final f = req.bodyFields;
          if (f['grant_type'] == 'authorization_code') {
            return http.Response(json.encode(_tokens(f['client_id']!, nonce)), 200);
          }
          if (f['grant_type'] == 'refresh_token') {
            refreshCount++;
            if (refreshDelay > Duration.zero) await Future<void>.delayed(refreshDelay);
            if (serverDown) return http.Response('boom', 503);
            if (refreshRejects) return http.Response('{"error":"invalid_grant"}', 400);
            return http.Response(json.encode(_tokens(f['client_id']!, nonce)), 200);
          }
        }
        if (req.url.path.endsWith('/logout')) return http.Response('', 204);
        if (req.url.host == 'api.example.test') {
          apiCalls++;
          final token = req.headers['Authorization']?.substring(7);
          if (apiStatus == 403) return http.Response('forbidden', 403);
          if (apiStatus == 401 && (alwaysReject || !validAccess.contains(token))) return http.Response('unauthorized', 401);
          return http.Response('ok', 200);
        }
        return http.Response('not found', 404);
      });

  Map<String, Object?> _tokens(String clientId, String nonce) {
    issued++;
    final access = 'access-$issued';
    validAccess.add(access);
    return {
      'access_token': access,
      'refresh_token': 'refresh-$issued',
      'expires_in': 300,
      'id_token': jwt({'iss': issuer, 'aud': clientId, 'nonce': nonce}),
    };
  }
}
