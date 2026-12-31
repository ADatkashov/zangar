import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'phone.dart';

/// What the sign-in UI shows. One value at a time; the controller never runs two sign-ins in parallel.
enum SignInPhase {
  /// Reading the stored session (no network).
  restoring,
  signedOut,

  /// Probing Identity (free tier may be asleep): [AuthController.waking] tells whether it is slow.
  connecting,

  /// System browser is open (fallback only, see [AuthController.browserFallback]); the user enters the phone and the SMS code there.
  inBrowser,

  /// Native flow: the phone was submitted, the server is sending the SMS.
  sendingCode,

  /// Native flow: the second in-app screen, waiting for the SMS code.
  codeEntry,

  /// Native flow: the code is being checked and the session created.
  verifying,

  /// Callback received, exchanging the code.
  completing,
  signedIn,
  cancelled,
  failed,

  /// Identity did not wake within the bounded budget. The stored session (if any) is untouched.
  unavailable,
  sessionExpired,
}

/// Drives sign-in, session restore, refresh and logout on top of the shared SDK. Contains no OIDC logic of its own.
class AuthController extends ChangeNotifier {
  AuthController({required this.session, required this.warmUp, this.beforeLogout, DateTime Function()? now}) : _now = now ?? DateTime.now {
    _eventsSub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(SignInPhase.sessionExpired);
    });
  }

  final IdentitySession session;
  final IdentityWarmUp warmUp;

  /// Runs before the tokens are wiped (push: revoke the device while the session can still authenticate it). Never blocks logout.
  final Future<void> Function()? beforeLogout;
  final DateTime Function() _now;

  SignInPhase _phase = SignInPhase.restoring;
  bool _waking = false;
  CancelToken? _cancel;
  StreamSubscription<IdentityEvent>? _eventsSub;
  StreamSubscription<WarmUpStatus>? _warmSub;
  bool _busy = false;
  bool _refreshing = false;
  String? _lastError;
  String? _signInMethod;
  DateTime? _lastRefreshOk;
  bool _refreshFailed = false;
  NativePhoneChallenge? _challenge;
  String? _phone;
  NativeSignInError? _phoneError;
  NativeSignInError? _codeError;
  bool _browserFallback = false;

  SignInPhase get phase => _phase;

  /// How the sign-in that just succeeded was done (`phone_otp`, `passkey`, `browser`), once; null for a restored session.
  String? takeSignInMethod() {
    final m = _signInMethod;
    _signInMethod = null;
    return m;
  }

  /// True once Identity took longer than the SDK's `wakingAfter`: show the "service is waking up" text.
  bool get waking => _waking;
  bool get refreshing => _refreshing;
  bool get refreshFailed => _refreshFailed;
  DateTime? get lastRefreshOk => _lastRefreshOk;

  /// Short technical reason for the failed state (never contains tokens or phone numbers).
  String? get lastError => _lastError;

  /// The phone number of the current native attempt (E.164), kept in memory only. Null after sign-in, Back or app restart.
  String? get phone => _phone;

  /// The pending SMS request (code length, resend time). Null outside the code screen.
  NativePhoneChallenge? get challenge => _challenge;

  /// Last error of the phone screen, or null. Never contains the number or a code.
  NativeSignInError? get phoneError => _phoneError;

  /// Last error of the code screen, or null.
  NativeSignInError? get codeError => _codeError;

  /// True when the server could not offer the native screens (not enabled, or the account needs a browser step) and the system
  /// browser is used instead. The UI says so; it is never silent.
  bool get browserFallback => _browserFallback;

  /// True when the current code cannot be tried again (expired or attempts spent): only "send a new code" makes sense.
  bool get codeDead => _codeError == NativeSignInError.expired || _codeError == NativeSignInError.tooManyAttempts;

  /// Seconds until a new code may be requested; 0 when it may be requested now.
  int get resendSeconds {
    final c = _challenge;
    if (c == null) return 0;
    final left = c.resendAt.difference(_now());
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  /// True while a sign-in attempt is in flight. A second [signIn] is ignored.
  bool get busy => _busy;

  void _set(SignInPhase p) {
    if (_phase == p) return;
    _phase = p;
    notifyListeners();
  }

  /// App start (cold or warm): restores the saved session from the Keystore without any network call.
  Future<void> bootstrap() async {
    final restored = await session.restore();
    _set(restored ? SignInPhase.signedIn : SignInPhase.signedOut);
  }

  /// Starts exactly one sign-in: wake Identity (bounded), open the system browser, exchange the code.
  /// Ignored while another attempt is running. No OTP is sent from here: the SMS is requested by the user on the Keycloak page.
  Future<void> signIn() => _browserSignIn(session.login, 'browser');

  /// Signs in with a passkey alone (no SMS): the same guarded attempt, straight to the passkey in the system browser.
  Future<void> signInWithPasskey() => _browserSignIn(session.loginWithPasskey, 'passkey');

  Future<void> _browserSignIn(Future<void> Function() login, String method) async {
    if (_busy) return;
    _busy = true;
    _waking = false;
    _lastError = null;
    final cancel = _cancel = CancelToken();
    _set(SignInPhase.connecting);
    _warmSub?.cancel();
    _warmSub = warmUp.status.listen((s) {
      final w = s.phase == WarmUpPhase.waking;
      if (w != _waking) {
        _waking = w;
        notifyListeners();
      }
    });
    // The final phase is applied only AFTER the attempt is released, so a listener that reacts to it (Retry / Back) is never
    // ignored by the single-flight guard.
    var result = SignInPhase.signedIn;
    try {
      await warmUp.ensureAwake(cancel: cancel);
      if (cancel.isCancelled) throw WarmUpCancelledException();
      _waking = false;
      _set(SignInPhase.inBrowser);
      // SDK: PKCE + state + nonce, system browser, callback validation, token exchange, secure storage write.
      await login();
    } on WarmUpCancelledException {
      result = SignInPhase.cancelled;
    } on LoginCancelledException {
      result = SignInPhase.cancelled;
    } on IdentityUnavailableException {
      result = SignInPhase.unavailable;
    } on LoginFailedException catch (e) {
      _lastError = e.reason;
      result = SignInPhase.failed;
    } on Object catch (e) {
      _lastError = e.runtimeType.toString();
      result = SignInPhase.failed;
    } finally {
      await _warmSub?.cancel();
      _warmSub = null;
      _cancel = null;
      _waking = false;
      _busy = false;
    }
    if (result == SignInPhase.signedIn) _signInMethod = method;
    _set(result);
    notifyListeners();
  }

  /// Native screen 1 -> 2: validates the number locally (convenience only), wakes Identity (bounded), asks the server to send the
  /// SMS and shows the code screen. All code, expiry and rate-limit rules stay on the server.
  Future<void> submitPhone(String raw) async {
    if (_busy) return;
    final phone = normalizePhone(raw);
    _phoneError = null;
    _codeError = null;
    _browserFallback = false;
    if (phone == null) {
      _phoneError = NativeSignInError.invalidPhone;
      notifyListeners();
      return;
    }
    _phone = phone;
    await _requestCode(phone, resend: false);
  }

  /// Sends a new code to the same number. Refused locally while the server's resend wait runs (the server enforces it anyway).
  Future<void> resendCode() async {
    final phone = _phone;
    if (_busy || phone == null || resendSeconds > 0) return;
    await _requestCode(phone, resend: true);
  }

  Future<void> _requestCode(String phone, {required bool resend}) async {
    _busy = true;
    _waking = false;
    final cancel = _cancel = CancelToken();
    final back = resend ? SignInPhase.codeEntry : SignInPhase.signedOut;
    if (!resend) _set(SignInPhase.connecting);
    _warmSub?.cancel();
    _warmSub = warmUp.status.listen((s) {
      final w = s.phase == WarmUpPhase.waking;
      if (w != _waking) {
        _waking = w;
        notifyListeners();
      }
    });
    var result = SignInPhase.codeEntry;
    var browser = false;
    try {
      await warmUp.ensureAwake(cancel: cancel);
      if (cancel.isCancelled) throw WarmUpCancelledException();
      _waking = false;
      if (!resend) _set(SignInPhase.sendingCode);
      _challenge = await session.requestPhoneCode(phone);
      if (resend) _codeError = null;
    } on WarmUpCancelledException {
      result = back;
    } on IdentityUnavailableException {
      result = SignInPhase.unavailable;
    } on NativeSignInException catch (e) {
      if (e.needsBrowser) {
        browser = true;
      } else if (resend) {
        _codeError = e.kind;
        result = SignInPhase.codeEntry;
      } else {
        _phoneError = e.kind;
        result = SignInPhase.signedOut;
      }
    } on Object catch (e) {
      _lastError = e.runtimeType.toString();
      result = SignInPhase.failed;
    } finally {
      await _warmSub?.cancel();
      _warmSub = null;
      _cancel = null;
      _waking = false;
      _busy = false;
    }
    if (browser) return _fallToBrowser();
    _set(result);
    notifyListeners();
  }

  /// Native screen 2: sends the typed code to the server and, when it is right, completes the sign-in.
  Future<void> submitCode(String code) async {
    final ch = _challenge;
    if (_busy || ch == null || codeDead) return;
    final clean = code.trim();
    if (!RegExp(r'^\d{4,10}$').hasMatch(clean) || clean.length != ch.codeLength) {
      _codeError = NativeSignInError.invalidCode;
      notifyListeners();
      return;
    }
    _busy = true;
    _codeError = null;
    _set(SignInPhase.verifying);
    var result = SignInPhase.signedIn;
    var browser = false;
    try {
      await session.verifyPhoneCode(ch, clean);
      _challenge = null;
      _phone = null;
    } on NativeSignInException catch (e) {
      if (e.needsBrowser) {
        browser = true;
      } else {
        _codeError = e.kind;
        result = SignInPhase.codeEntry;
      }
    } on LoginFailedException catch (e) {
      _lastError = e.reason;
      result = SignInPhase.failed;
    } on Object catch (e) {
      _lastError = e.runtimeType.toString();
      result = SignInPhase.failed;
    } finally {
      _busy = false;
    }
    if (browser) return _fallToBrowser();
    if (result == SignInPhase.signedIn) _signInMethod = 'phone_otp';
    _set(result);
    notifyListeners();
  }

  /// Back from the code screen to the phone screen (the number stays typed in the field).
  void editPhone() {
    if (_busy) return;
    _challenge = null;
    _codeError = null;
    _set(SignInPhase.signedOut);
  }

  Future<void> _fallToBrowser() async {
    _challenge = null;
    _codeError = null;
    _browserFallback = true;
    notifyListeners();
    await signIn();
  }

  /// "Try again" after a failure: repeats the native attempt for the same number, or the browser sign-in when none was started.
  Future<void> retry() => _phone != null ? submitPhone(_phone!) : signIn();

  /// Cancels the wake-up wait. Once the browser is open it is closed by the user (back / close); the result is then "cancelled".
  void cancel() => _cancel?.cancel();

  /// Back to the sign-in screen after cancel / error. Does not start anything by itself.
  void dismiss() {
    if (!_busy && _phase != SignInPhase.signedIn) {
      _browserFallback = false;
      _phoneError = null;
      _set(SignInPhase.signedOut);
    }
  }

  /// Forces a refresh-token exchange (single-flight in the SDK). A network failure keeps the session.
  Future<void> refreshNow() async {
    if (_refreshing) return;
    _refreshing = true;
    _refreshFailed = false;
    notifyListeners();
    try {
      await session.accessToken(forceRefresh: true);
      _lastRefreshOk = DateTime.now();
    } on SessionExpiredException {
      _set(SignInPhase.sessionExpired);
    } on Object {
      _refreshFailed = true; // IdentityNetworkException: session kept
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  /// SDK logout: asks the server to end the session (best effort) and always wipes the local copy.
  Future<void> logout() async {
    try {
      await beforeLogout?.call();
    } on Object {
      // Logout must always complete.
    }
    await session.logout();
    _challenge = null;
    _phone = null;
    _phoneError = null;
    _codeError = null;
    _browserFallback = false;
    _lastRefreshOk = null;
    _refreshFailed = false;
    _set(SignInPhase.signedOut);
  }

  @override
  void dispose() {
    _eventsSub?.cancel();
    _warmSub?.cancel();
    super.dispose();
  }
}
