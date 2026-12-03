import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// What the sign-in UI shows. One value at a time; the controller never runs two sign-ins in parallel.
enum SignInPhase {
  /// Reading the stored session (no network).
  restoring,
  signedOut,

  /// Probing Identity (free tier may be asleep): [AuthController.waking] tells whether it is slow.
  connecting,

  /// System browser is open; the user enters the phone and the SMS code there.
  inBrowser,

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
  AuthController({required this.session, required this.warmUp}) {
    _eventsSub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(SignInPhase.sessionExpired);
    });
  }

  final IdentitySession session;
  final IdentityWarmUp warmUp;

  SignInPhase _phase = SignInPhase.restoring;
  bool _waking = false;
  CancelToken? _cancel;
  StreamSubscription<IdentityEvent>? _eventsSub;
  StreamSubscription<WarmUpStatus>? _warmSub;
  bool _busy = false;
  bool _refreshing = false;
  String? _lastError;
  DateTime? _lastRefreshOk;
  bool _refreshFailed = false;

  SignInPhase get phase => _phase;

  /// True once Identity took longer than the SDK's `wakingAfter`: show the "service is waking up" text.
  bool get waking => _waking;
  bool get refreshing => _refreshing;
  bool get refreshFailed => _refreshFailed;
  DateTime? get lastRefreshOk => _lastRefreshOk;

  /// Short technical reason for the failed state (never contains tokens or phone numbers).
  String? get lastError => _lastError;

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
  Future<void> signIn() async {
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
      await session.login();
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
    _set(result);
    notifyListeners();
  }

  /// Cancels the wake-up wait. Once the browser is open it is closed by the user (back / close); the result is then "cancelled".
  void cancel() => _cancel?.cancel();

  /// Back to the sign-in screen after cancel / error. Does not start anything by itself.
  void dismiss() {
    if (!_busy && _phase != SignInPhase.signedIn) _set(SignInPhase.signedOut);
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
    await session.logout();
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
