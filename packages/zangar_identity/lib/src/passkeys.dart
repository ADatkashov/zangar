part of 'session.dart';

/// One passkey of the signed-in account, as the identity server lists it.
class Passkey {
  const Passkey({required this.id, required this.label, this.createdAt});
  final String id;
  final String label;
  final DateTime? createdAt;
}

enum PasskeyRegistration { registered, cancelled, failed }

enum PasskeyFailure {
  /// The server does not offer passkeys to this app (Control, or an older server).
  unavailable,
  network,
}

class PasskeyException implements Exception {
  PasskeyException(this.failure, [this.detail = '']);
  final PasskeyFailure failure;
  final String detail;
  @override
  String toString() => 'PasskeyException(${failure.name}${detail.isEmpty ? '' : ' $detail'})';
}

/// Passkeys (WebAuthn). The ceremony itself is Keycloak's own page in the system browser, where the operating system asks
/// for the fingerprint, face or screen lock; no key material or biometric ever reaches the app.
extension IdentityPasskeys on IdentitySession {
  static const _offeredKey = 'zangar.passkey.offered.';

  /// The account of the current session (`sub`), or null when signed out.
  String? get userId {
    final t = _tokens;
    return t == null ? null : unverifiedClaims(t.accessToken)['sub'] as String?;
  }

  /// Signs in with a passkey alone: no phone number and no SMS. The sign-in pages still offer the phone when the user
  /// cancels the system sheet or has no passkey on this device.
  Future<void> loginWithPasskey() => _browserLogin(const {'zangar_passkey': '1'});

  Future<List<Passkey>> listPasskeys() async {
    final res = await _passkeyCall('GET', 'credentials');
    if (res.statusCode != 200) throw _passkeyError(res);
    final Object? body;
    try {
      body = json.decode(res.body);
    } on FormatException {
      throw PasskeyException(PasskeyFailure.network, 'malformed list');
    }
    if (body is! List) throw PasskeyException(PasskeyFailure.network, 'malformed list');
    return [
      for (final item in body.whereType<Map<String, dynamic>>())
        if (item['id'] case final String id)
          Passkey(
            id: id,
            label: item['label'] as String? ?? '',
            createdAt: switch (item['created_at']) { final int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true), _ => null },
          ),
    ];
  }

  /// Removes a passkey of this account; removing one that is already gone succeeds. The server wants a sign-in at most five
  /// minutes old: after an older one the system browser asks for the passkey or an SMS code first. Returns false when the
  /// user closes it, and nothing is removed.
  Future<bool> deletePasskey(String id) async {
    final path = 'credentials/${Uri.encodeComponent(id)}';
    var res = await _passkeyCall('DELETE', path);
    if (res.statusCode == 409) {
      final me = userId;
      if (me == null) throw SessionExpiredException();
      final p = PkceSession();
      final callback = await _browser.authorize(_authorizationUrl(p, const {'zangar_passkey': '1', 'prompt': 'login'}), config.callbackScheme);
      if (callback == null) return false;
      final fresh = await _browserTokens(callback, p);
      if (unverifiedClaims(fresh.accessToken)['sub'] != me) {
        await _finishBrowserSession(fresh, end: true);
        throw PasskeyException(PasskeyFailure.network, 'another account');
      }
      try {
        res = await _http.delete(Uri.parse('${config.issuer}/zangar-passkeys/$path'), headers: {'Authorization': 'Bearer ${fresh.accessToken}'}).timeout(IdentitySession._nativeStepTimeout);
      } on Object catch (e) {
        throw PasskeyException(PasskeyFailure.network, e.runtimeType.toString());
      } finally {
        await _finishBrowserSession(fresh, end: true);
      }
    }
    if (res.statusCode != 204 && res.statusCode != 404) throw _passkeyError(res);
    return true;
  }

  /// Registers a new passkey for the signed-in account. A recent sign-in is carried into the system browser with a one-time
  /// ticket; after an older one the server asks the user to sign in again there. The app keeps its own session either way.
  Future<PasskeyRegistration> addPasskey() async {
    final me = userId;
    if (me == null) throw SessionExpiredException();
    final p = PkceSession();
    final res = await _passkeyCall('POST', 'handoff', body: {'code_challenge': p.challenge});
    String? ticket;
    if (res.statusCode == 200) {
      ticket = _jsonBody(res)['ticket'] as String?;
      if (ticket == null) throw PasskeyException(PasskeyFailure.network, 'malformed handoff');
    } else if (res.statusCode != 409) {
      throw _passkeyError(res);
    }
    final url = _authorizationUrl(p, {
      'kc_action': 'webauthn-register-passwordless',
      // Without a ticket the browser must not trust whatever cookie it holds: ask for a fresh sign-in.
      if (ticket != null) 'zangar_handoff': ticket else 'prompt': 'login',
    });
    final callback = await _browser.authorize(url, config.callbackScheme);
    if (callback == null) return PasskeyRegistration.cancelled;
    final q = callback.queryParameters;
    if (q['state'] != p.state) throw LoginFailedException('state mismatch');
    if ((q['code'] ?? '').isEmpty) return PasskeyRegistration.failed;
    final tokens = await _browserTokens(callback, p);
    final claims = unverifiedClaims(tokens.accessToken);
    final sameAccount = claims['sub'] == me;
    // A handoff session is ours to end; an SSO session the browser already had may be another app's and stays.
    await _finishBrowserSession(tokens, end: ticket == null || claims['zangar_handoff'] == true);
    return switch (q['kc_action_status']) {
      'success' when sameAccount => PasskeyRegistration.registered,
      'cancelled' => PasskeyRegistration.cancelled,
      _ => PasskeyRegistration.failed,
    };
  }

  /// The tokens of a browser round trip made beside the app's session.
  Future<TokenSet> _browserTokens(Uri callback, PkceSession p) async {
    final q = callback.queryParameters;
    final code = q['code'];
    if (q['state'] != p.state) throw LoginFailedException('state mismatch');
    if (code == null || code.isEmpty) throw PasskeyException(PasskeyFailure.network, 'no code');
    final res = await _post({
      'grant_type': 'authorization_code',
      'client_id': config.clientId,
      'code': code,
      'redirect_uri': config.redirectUri,
      'code_verifier': p.verifier,
    });
    if (res.statusCode != 200) throw PasskeyException(PasskeyFailure.network, 'token ${res.statusCode}');
    final tokens = TokenSet.fromTokenResponse(json.decode(res.body) as Map<String, dynamic>, _now());
    _validateIdToken(tokens.idToken, p.nonce);
    return tokens;
  }

  /// When the browser used the app's very own server session, its newest refresh token is the valid one. Otherwise the
  /// browser's session never replaces the app's; [end] also signs it out so it does not outlive the action.
  Future<void> _finishBrowserSession(TokenSet tokens, {required bool end}) async {
    final claims = unverifiedClaims(tokens.accessToken);
    final current = _tokens;
    final mine = current == null ? null : unverifiedClaims(current.accessToken);
    if (mine != null && claims['sub'] == mine['sub'] && mine['sid'] != null && claims['sid'] == mine['sid']) {
      await _accept(tokens);
    } else if (end) {
      try {
        await _post({'client_id': config.clientId, 'refresh_token': tokens.refreshToken}, endpoint: config.logoutEndpoint);
      } on Object {
        // best effort: the server session expires by itself
      }
    }
  }

  /// True once per account and device, while the account has no passkey at all. Any failure means "do not ask now".
  Future<bool> shouldOfferPasskey() async {
    final me = userId;
    if (me == null || await _store.read('$_offeredKey$me') != null) return false;
    try {
      return (await listPasskeys()).isEmpty;
    } on Object {
      return false;
    }
  }

  /// Remembers that this account was asked on this device (accepted or skipped).
  Future<void> markPasskeyOffered() async {
    final me = userId;
    if (me != null) await _store.write('$_offeredKey$me', '1');
  }

  Future<http.Response> _passkeyCall(String method, String path, {Map<String, String>? body}) async {
    try {
      return await send(() {
        final r = http.Request(method, Uri.parse('${config.issuer}/zangar-passkeys/$path'))..headers['Accept'] = 'application/json';
        if (body != null) {
          r.headers['Content-Type'] = 'application/json';
          r.body = json.encode(body);
        }
        return r;
      }).timeout(IdentitySession._nativeStepTimeout);
    } on SessionExpiredException {
      rethrow;
    } on Object catch (e) {
      throw PasskeyException(PasskeyFailure.network, e.runtimeType.toString());
    }
  }

  PasskeyException _passkeyError(http.Response res) =>
      PasskeyException(res.statusCode == 404 ? PasskeyFailure.unavailable : PasskeyFailure.network, 'status ${res.statusCode}');
}
