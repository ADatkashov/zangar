import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'biometrics.dart';

/// Why the app is still locked.
enum LockProblem { failed, cancelled, lockedOut, unavailable, changed }

/// The biometric lock of one app: whether it is on, whether the app is locked now, and unlocking.
///
/// It never creates, extends or replaces a session. It is turned on per account and device, and is forgotten as soon as the
/// session ends (sign-out, revocation or expiry), after which only a full Identity sign-in opens the account.
class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  AppLock({
    required this.session,
    required this._store,
    Biometrics? biometrics,
    this.grace = const Duration(minutes: 2),
    DateTime Function()? now,
  })  : _biometrics = biometrics ?? DeviceBiometrics(),
        _now = now ?? DateTime.now;

  static const _key = 'zangar.applock';
  static const _declinedKey = 'zangar.applock.declined.';

  final IdentitySession session;
  final SecureStore _store;
  final Biometrics _biometrics;
  final DateTime Function() _now;

  /// How long the app may stay in the background before it locks again. A cold start always locks.
  final Duration grace;

  ({String sub, String marker})? _record;
  bool _locked = false;
  bool _busy = false;
  bool _signingOut = false;
  LockProblem? _problem;
  DateTime? _leftAt;
  StreamSubscription<AuthState>? _states;
  Completer<void>? _unlocking;

  bool get enabled => _record != null;
  bool get locked => _locked;

  /// A system prompt or a sign-out is running.
  bool get busy => _busy;
  LockProblem? get problem => _problem;

  /// The session ended: the screens of this feature close themselves.
  Stream<void> get signedOut => session.states.where((s) => s != AuthState.authenticated);

  /// Call once before the app shows anything and before the session is used: locks when the stored session belongs to an
  /// account that turned the lock on. No network.
  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    _states = session.states.listen((s) {
      if (s != AuthState.authenticated && !_signingOut) unawaited(_forget());
    });
    final String? raw;
    try {
      raw = await _store.read(_key);
    } on Object {
      return; // The same storage holds the session: there is nothing to open either.
    }
    if (raw == null) return; // Off: the app restores its session as before.
    var restored = true;
    try {
      restored = await session.restore();
    } on Object {
      // Cannot tell whether a session is there: stay covered.
    }
    String? sub, marker;
    try {
      final j = json.decode(raw) as Map<String, dynamic>;
      sub = j['sub'] as String?;
      marker = j['marker'] as String?;
    } on Object {
      // An unreadable setting: handled below as a changed enrolment, so a full sign-in is needed.
    }
    if (!restored || (sub != null && session.userId != null && sub != session.userId)) {
      await _forget();
      return;
    }
    _record = (sub: sub ?? session.userId ?? '', marker: marker ?? '');
    _locked = true;
    notifyListeners();
  }

  /// Completes at once when the app is not locked, else when it is unlocked or signed out.
  Future<void> whenUnlocked() => _locked ? (_unlocking ??= Completer<void>()).future : Future<void>.value();

  Future<bool> available() => _biometrics.available();

  /// Asks for the fingerprint or face and opens the app. The enrolment is checked before and after the prompt.
  Future<void> unlock(BiometricPromptText text) async {
    final record = _record;
    if (!_locked || _busy || record == null) return;
    _busy = true;
    _problem = null;
    notifyListeners();
    var problem = await _enrolmentProblem(record.marker);
    if (problem != LockProblem.changed) {
      final result = await _biometrics.authenticate(text);
      problem = switch (result) {
        BiometricResult.success => await _enrolmentProblem(record.marker),
        BiometricResult.failed => LockProblem.failed,
        BiometricResult.cancelled => LockProblem.cancelled,
        BiometricResult.lockedOut => LockProblem.lockedOut,
        BiometricResult.notEnrolled => LockProblem.changed,
        BiometricResult.unavailable => LockProblem.unavailable,
      };
    }
    _busy = false;
    // The session may have ended while the prompt was open: the lock is then already gone.
    if (_record == null) return notifyListeners();
    _problem = problem;
    if (problem == null) {
      _open();
      unawaited(_confirmSession());
    } else {
      notifyListeners();
    }
  }

  Future<LockProblem?> _enrolmentProblem(String marker) async => switch (await _biometrics.check(marker)) {
        true => null,
        false => LockProblem.changed,
        null => LockProblem.unavailable,
      };

  /// The server may have revoked the session while the app was closed: ask now. A network failure keeps the session.
  Future<void> _confirmSession() async {
    try {
      await session.accessToken(forceRefresh: true);
    } on Object {
      // Expiry is announced by the session itself; anything else is retried by the next request.
    }
  }

  /// "Sign in another way": a full sign-out through the app. The app stays covered until it has finished.
  Future<void> signOutInstead(Future<void> Function() signOut) async {
    if (_busy) return;
    _busy = true;
    _signingOut = true;
    notifyListeners();
    try {
      await signOut();
    } finally {
      _signingOut = false;
      _busy = false;
      if (session.state == AuthState.authenticated) {
        _problem = LockProblem.failed;
        notifyListeners();
      } else {
        await _forget();
      }
    }
  }

  /// Turns the lock on for the signed-in account. Null when done, else why it was not.
  Future<LockProblem?> enable(BiometricPromptText text) async {
    final sub = session.userId;
    if (sub == null || _busy || !await _biometrics.available()) return LockProblem.unavailable;
    _busy = true;
    try {
      final result = await _biometrics.authenticate(text);
      if (result != BiometricResult.success) return _problemOf(result);
      final marker = await _biometrics.mark();
      if (marker == null || session.userId != sub) return LockProblem.unavailable;
      await _store.write(_key, json.encode({'sub': sub, 'marker': marker}));
      _record = (sub: sub, marker: marker);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Turns the lock off, after the same check that opens the app.
  Future<LockProblem?> disable(BiometricPromptText text) async {
    if (_record == null || _busy) return null;
    _busy = true;
    try {
      final result = await _biometrics.authenticate(text);
      if (result != BiometricResult.success) return _problemOf(result);
      await _forget();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  static LockProblem _problemOf(BiometricResult r) => switch (r) {
        BiometricResult.cancelled => LockProblem.cancelled,
        BiometricResult.lockedOut => LockProblem.lockedOut,
        BiometricResult.failed => LockProblem.failed,
        _ => LockProblem.unavailable,
      };

  /// Whether to propose the lock after a sign-in: supported, off, and not declined by this account on this device.
  Future<bool> shouldOffer() async {
    final sub = session.userId;
    if (sub == null || enabled || !await _biometrics.available()) return false;
    return await _store.read('$_declinedKey$sub') == null;
  }

  Future<void> decline() async {
    final sub = session.userId;
    if (sub != null) await _store.write('$_declinedKey$sub', '1');
  }

  void _open() {
    _locked = false;
    _problem = null;
    _leftAt = null;
    _unlocking?.complete();
    _unlocking = null;
    notifyListeners();
  }

  Future<void> _forget() async {
    _record = null;
    _open();
    await _store.delete(_key);
    await _biometrics.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftAt ??= _now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null) unawaited(_onReturn(left));
    }
  }

  Future<void> _onReturn(DateTime left) async {
    final record = _record;
    if (record == null || _locked || _busy || session.state != AuthState.authenticated) return;
    final away = _now().difference(left);
    // A clock moved backwards counts as a long absence.
    var lock = away.isNegative || away >= grace;
    // Enrolment can only be changed outside the app, so look on every return.
    final changed = !lock && await _biometrics.check(record.marker) == false;
    if ((lock || changed) && _record != null) {
      _locked = true;
      _problem = changed ? LockProblem.changed : null;
      notifyListeners();
    }
  }

  /// While locked, Back leaves the app instead of closing screens hidden behind the lock.
  @override
  Future<bool> didPopRoute() async {
    if (!_locked) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_states?.cancel());
    super.dispose();
  }
}
