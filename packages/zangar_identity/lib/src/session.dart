import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'browser.dart';
import 'config.dart';
import 'errors.dart';
import 'native_phone.dart';
import 'pkce.dart';
import 'storage.dart';
import 'tokens.dart';

part 'passkeys.dart';

enum AuthState { unknown, unauthenticated, authenticated, sessionExpired }

/// Events the app reacts to without parsing HTTP: a forbidden response means "signed in, not allowed" (show an access screen,
/// do NOT sign out); sessionExpired means "sign in again".
enum IdentityEvent { forbidden, sessionExpired }

class IdentitySession {
  IdentitySession({
    required this.config,
    required SecureStore store,
    required AuthBrowser browser,
    http.Client? httpClient,
    DateTime Function()? now,
    this.tokenTimeout = const Duration(seconds: 30),
  })  : _store = store,
        _browser = browser,
        _http = httpClient ?? http.Client(),
        _now = now ?? (() => DateTime.now().toUtc());

  static const _storeKey = 'zangar.identity.session';
  static const _abandonAfter = 4;
  static const _uiLocales = {'ru', 'kk', 'en'};

  /// The language the app shows now (`ru`, `kk` or `en`), sent as `ui_locales` so the server writes the SMS code and its
  /// sign-in pages in it. Read at every request, so a change applies to the next code. Null or another value sends nothing.
  String? Function()? language;

  String? get _uiLocale {
    final code = language?.call();
    return _uiLocales.contains(code) ? code : null;
  }

  final IdentityConfig config;

  /// How long a caller waits for the token or logout endpoint. Without a bound one stalled connection holds the single-flight
  /// refresh, and with it every later request of the app, until the operating system drops the socket. The request itself is
  /// only abandoned after [_abandonAfter] times this: a late answer carries the rotated refresh token, and losing it would
  /// sign the user out.
  final Duration tokenTimeout;
  final SecureStore _store;
  final AuthBrowser _browser;
  final http.Client _http;
  final DateTime Function() _now;

  TokenSet? _tokens;
  Future<TokenSet>? _refreshing; // single-flight: at most one refresh request is ever in flight
  // Bumped whenever the session is replaced or ended. A request that started under an older number must not touch
  // the current session: a late refresh would otherwise bring a signed-out account back.
  int _generation = 0;
  AuthState _state = AuthState.unknown;
  final _states = StreamController<AuthState>.broadcast();
  final _events = StreamController<IdentityEvent>.broadcast();

  AuthState get state => _state;
  Stream<AuthState> get states => _states.stream;
  Stream<IdentityEvent> get events => _events.stream;

  void _set(AuthState s) {
    if (_state == s) return;
    _state = s;
    _states.add(s);
  }

  /// Loads a previous session from secure storage. Does not touch the network.
  /// A keystore or keychain that cannot be read counts as signed out for this start, so the app never stays on its
  /// splash screen; the stored session is kept and read again next time.
  Future<bool> restore() async {
    final String? raw;
    try {
      raw = await _store.read(_storeKey);
    } on Object {
      _set(AuthState.unauthenticated);
      return false;
    }
    if (raw == null) {
      _set(AuthState.unauthenticated);
      return false;
    }
    try {
      _tokens = TokenSet.fromJson(json.decode(raw) as Map<String, dynamic>);
    } on Object {
      try {
        await _store.delete(_storeKey);
      } on Object {
        // Unreadable and undeletable: signing in again overwrites it.
      }
      _set(AuthState.unauthenticated);
      return false;
    }
    _set(AuthState.authenticated);
    return true;
  }

  /// Authorization Code + PKCE (S256) in the system browser, with state and nonce validation.
  Future<void> login() => _browserLogin(const {});

  Uri _authorizationUrl(PkceSession p, Map<String, String> extra) => config.authorizationEndpoint.replace(queryParameters: {
        'client_id': config.clientId,
        'response_type': 'code',
        'scope': config.scopes.join(' '),
        'redirect_uri': config.redirectUri,
        'state': p.state,
        'nonce': p.nonce,
        'code_challenge': p.challenge,
        'code_challenge_method': 'S256',
        if (_uiLocale case final locale?) 'ui_locales': locale,
        ...extra,
      });

  Future<void> _browserLogin(Map<String, String> extra) async {
    final p = PkceSession();
    final callback = await _browser.authorize(_authorizationUrl(p, extra), config.callbackScheme);
    if (callback == null) throw LoginCancelledException();
    final q = callback.queryParameters;
    if (q['error'] != null) throw LoginFailedException('provider error: ${q['error']}');
    if (q['state'] != p.state) throw LoginFailedException('state mismatch');
    final code = q['code'];
    if (code == null || code.isEmpty) throw LoginFailedException('missing code');

    await _exchangeCode(code, p);
  }

  // ---- Native phone sign-in (ADR-009, amended 2026-12-06): the four ZANGAR apps; the server gates each client. Both screens live in the app; no browser is opened. ----

  Uri get _nativeBase => Uri.parse('${config.issuer}/zangar-native-auth/otp');

  /// Asks the server to send an SMS code to [phone] (E.164). The server applies the same one-time-code rules as the browser flow:
  /// resend cooldown, per-number and per-network limits, and an answer that does not reveal whether the number is known.
  Future<NativePhoneChallenge> requestPhoneCode(String phone) async {
    _requireNativeClient();
    final p = PkceSession();
    final res = await _nativePost('request', {
      'client_id': config.clientId,
      'redirect_uri': config.redirectUri,
      'phone': phone,
      'code_challenge': p.challenge,
      'state': p.state,
      'nonce': p.nonce,
      'scope': config.scopes.join(' '),
      if (_uiLocale case final locale?) 'ui_locales': locale,
    });
    final body = _jsonBody(res);
    if (res.statusCode != 200) throw _nativeError(res.statusCode, body);
    final txn = body['txn'];
    final length = body['code_length'];
    final resend = body['resend_after'];
    final expires = body['expires_in'];
    if (txn is! String || txn.isEmpty || length is! int || resend is! num || expires is! num) {
      // Field names and runtime types only (never a value: txn is a secret handle).
      throw NativeSignInException(NativeSignInError.network,
          'malformed request answer txn=${txn.runtimeType} code_length=${length.runtimeType} resend_after=${resend.runtimeType} expires_in=${expires.runtimeType}');
    }
    return NativePhoneChallenge(
      txn: txn,
      codeLength: length,
      resendAfter: Duration(seconds: resend.toInt()),
      expiresIn: Duration(seconds: expires.toInt()),
      cooldown: body['notice'] == 'cooldown',
      pkce: p,
      sentAt: _now(),
    );
  }

  /// Checks [code] on the server and, when it is right, completes the sign-in with the STANDARD token endpoint: the server returns
  /// an ordinary PKCE-bound authorization code, which is exchanged and validated exactly like the browser flow's code.
  Future<void> verifyPhoneCode(NativePhoneChallenge challenge, String code) async {
    _requireNativeClient();
    final res = await _nativePost('verify', {'txn': challenge.txn, 'code': code});
    final body = _jsonBody(res);
    if (res.statusCode != 200) throw _nativeError(res.statusCode, body);
    final authCode = body['code'];
    if (body['state'] != challenge.pkce.state) throw LoginFailedException('state mismatch');
    final iss = body['iss'];
    if (iss != null && iss != config.issuer) throw LoginFailedException('issuer mismatch');
    if (authCode is! String || authCode.isEmpty) throw LoginFailedException('missing code');
    await _exchangeCode(authCode, challenge.pkce);
  }

  /// Native sign-in is for the four ZANGAR apps only. The server decides per client (attribute, role gate, DEV-only control exception).
  void _requireNativeClient() {
    if (!IdentityApp.values.any((a) => a.clientId == config.clientId)) {
      throw StateError('native phone sign-in is only available to the ZANGAR apps');
    }
  }

  /// One native sign-in step (send or check a code). No retry: the server counts every attempt and SMS.
  static const _nativeStepTimeout = Duration(seconds: 25);

  Future<http.Response> _nativePost(String step, Map<String, String> body) async {
    try {
      return await _http
          .post(Uri.parse('${_nativeBase}/$step'), headers: {'Content-Type': 'application/json', 'Accept': 'application/json'}, body: json.encode(body))
          .timeout(_nativeStepTimeout);
    } on Object catch (e) {
      throw NativeSignInException(NativeSignInError.network, e.runtimeType.toString());
    }
  }

  Map<String, dynamic> _jsonBody(http.Response res) {
    try {
      final b = json.decode(res.body);
      return b is Map<String, dynamic> ? b : const {};
    } on Object {
      return const {};
    }
  }

  NativeSignInException _nativeError(int status, Map<String, dynamic> body) {
    final e = body['error'];
    return switch ((status, e)) {
      (404, _) => NativeSignInException(NativeSignInError.unavailable),
      (409, _) => NativeSignInException(NativeSignInError.useBrowser),
      (400, 'invalid_phone') => NativeSignInException(NativeSignInError.invalidPhone),
      (401, _) => NativeSignInException(NativeSignInError.invalidCode),
      (410, _) => NativeSignInException(NativeSignInError.expired),
      (429, 'too_many_attempts') => NativeSignInException(NativeSignInError.tooManyAttempts),
      (429, _) => NativeSignInException(NativeSignInError.rateLimited),
      (503, _) => NativeSignInException(NativeSignInError.deliveryFailed),
      _ => NativeSignInException(NativeSignInError.network, 'status $status${_errorCode(e)}'),
    };
  }

  /// The server's short error code (`invalid_request`, ...) for the diagnostic detail; anything that is not a plain code is dropped.
  static String _errorCode(Object? e) => e is String && RegExp(r'^[a-z_]{1,40}$').hasMatch(e) ? ' $e' : '';

  Future<void> _exchangeCode(String code, PkceSession p) async {
    final res = await _post({
      'grant_type': 'authorization_code',
      'client_id': config.clientId,
      'code': code,
      'redirect_uri': config.redirectUri,
      'code_verifier': p.verifier,
    }).timeout(tokenTimeout);
    if (res.statusCode != 200) throw LoginFailedException('token endpoint answered ${res.statusCode}');
    final tokens = TokenSet.fromTokenResponse(json.decode(res.body) as Map<String, dynamic>, _now());
    _validateIdToken(tokens.idToken, p.nonce);
    _endGeneration();
    await _accept(tokens);
  }

  void _endGeneration() {
    _generation++;
    _refreshing = null;
  }

  void _validateIdToken(String? idToken, String nonce) {
    if (idToken == null) throw LoginFailedException('no id_token');
    final c = unverifiedClaims(idToken);
    if (c['iss'] != config.issuer) throw LoginFailedException('issuer mismatch');
    final aud = c['aud'];
    if (!(aud == config.clientId || (aud is List && aud.contains(config.clientId)))) throw LoginFailedException('audience mismatch');
    if (c['nonce'] != nonce) throw LoginFailedException('nonce mismatch');
  }

  Future<void> _accept(TokenSet t) async {
    final generation = _generation;
    await _store.write(_storeKey, json.encode(t.toJson())); // persist BEFORE use: a rotated token must never be lost
    if (generation != _generation) {
      // Signed out while the write was running.
      if (_tokens == null) await _store.delete(_storeKey);
      return;
    }
    _tokens = t;
    _set(AuthState.authenticated);
  }

  /// A valid access token. Refreshes (single-flight) when it is about to expire or [forceRefresh] is set.
  Future<String> accessToken({bool forceRefresh = false}) async {
    final t = _tokens;
    if (t == null) throw SessionExpiredException();
    if (!forceRefresh && t.isFresh(_now(), config.expirySkew)) return t.accessToken;
    return (await _refresh().timeout(tokenTimeout, onTimeout: () => throw IdentityNetworkException('token endpoint did not answer'))).accessToken;
  }

  Future<TokenSet> _refresh() {
    // Concurrent callers share ONE request. With refresh-token rotation and reuse detection, two parallel refreshes of the same
    // token would make Keycloak revoke the whole token family and sign the user out.
    final running = _refreshing;
    if (running != null) return running;
    late final Future<TokenSet> started;
    started = _doRefresh().whenComplete(() {
      if (identical(_refreshing, started)) _refreshing = null;
    });
    return _refreshing = started;
  }

  Future<TokenSet> _doRefresh() async {
    final current = _tokens;
    if (current == null) throw SessionExpiredException();
    final generation = _generation;
    final http.Response res;
    try {
      res = await _post({'grant_type': 'refresh_token', 'client_id': config.clientId, 'refresh_token': current.refreshToken});
    } on Object catch (e) {
      throw IdentityNetworkException(e.toString());
    }
    if (generation != _generation) {
      // The answer belongs to a session that has ended. Revoke a rotated token when nobody is signed in any more.
      if (res.statusCode == 200 && _tokens == null) {
        await _endServerSession(TokenSet.fromTokenResponse(json.decode(res.body) as Map<String, dynamic>, _now()));
      }
      throw SessionExpiredException();
    }
    if (res.statusCode == 200) {
      final t = TokenSet.fromTokenResponse(json.decode(res.body) as Map<String, dynamic>, _now());
      await _accept(t);
      if (generation != _generation) throw SessionExpiredException();
      return t;
    }
    if (res.statusCode == 400 || res.statusCode == 401) {
      await _expire();
      throw SessionExpiredException();
    }
    throw IdentityNetworkException('token endpoint answered ${res.statusCode}'); // 5xx/429: keep the session, try later
  }

  Future<void> _expire() async {
    _endGeneration();
    _tokens = null;
    await _store.delete(_storeKey);
    _set(AuthState.sessionExpired);
    _events.add(IdentityEvent.sessionExpired);
  }

  /// Sends [request] with a bearer token. 401: refresh once (unless another caller already did) and retry once; still 401 means
  /// the session is gone. 403: the user is signed in but not allowed: no refresh, [IdentityEvent.forbidden] is emitted.
  Future<http.Response> send(http.BaseRequest Function() build) async {
    final generation = _generation;
    final used = await accessToken();
    var res = await _sendWith(build(), used);
    if (res.statusCode == 401) {
      // Never retry one account's request with the token of the account that signed in after it.
      if (generation != _generation) throw SessionExpiredException();
      final latest = _tokens?.accessToken;
      final retryWith = (latest != null && latest != used) ? latest : await accessToken(forceRefresh: true);
      res = await _sendWith(build(), retryWith);
      if (res.statusCode == 401) {
        if (generation == _generation) await _expire();
        throw SessionExpiredException();
      }
    }
    if (res.statusCode == 403) _events.add(IdentityEvent.forbidden);
    return res;
  }

  Future<http.Response> _sendWith(http.BaseRequest r, String token) async {
    r.headers['Authorization'] = 'Bearer $token';
    return http.Response.fromStream(await _http.send(r));
  }

  /// Ends the server session (the refresh token is revoked) and forgets everything locally. Local data is cleared even when the
  /// network call fails.
  Future<void> logout() async {
    final t = _tokens;
    _endGeneration();
    _tokens = null;
    await _store.delete(_storeKey);
    _set(AuthState.unauthenticated);
    if (t != null) await _endServerSession(t);
  }

  Future<void> _endServerSession(TokenSet t) async {
    try {
      await _post({'client_id': config.clientId, 'refresh_token': t.refreshToken}, endpoint: config.logoutEndpoint).timeout(tokenTimeout);
    } on Object {
      // best effort: the server session expires by itself
    }
  }

  Future<http.Response> _post(Map<String, String> body, {Uri? endpoint}) =>
      _http
          .post(endpoint ?? config.tokenEndpoint, headers: {'Content-Type': 'application/x-www-form-urlencoded'}, body: body)
          .timeout(tokenTimeout * _abandonAfter);

  Future<void> dispose() async {
    await _states.close();
    await _events.close();
  }
}
