import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'phone.dart';

/// Where the two in-app sign-in screens are.
enum PhoneSignInPhase { phone, sendingCode, codeEntry, verifying, failed }

typedef RequestPhoneCode = Future<NativePhoneChallenge> Function(String phone);
typedef VerifyPhoneCode = Future<void> Function(NativePhoneChallenge challenge, String code);

/// Drives the phone and SMS-code screens (ADR-009). Every rule (code check, expiry, attempts, resend limits) lives on the server; this
/// class only forwards what the person typed and reports what the server answered. The system browser is used only when the server
/// says the native screens cannot finish (feature off, or the account needs a step the app cannot show): [onBrowserFallback].
class PhoneSignInController extends ChangeNotifier {
  PhoneSignInController({
    required this.requestCode,
    required this.verifyCode,
    required this.onSignedIn,
    required this.onBrowserFallback,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final RequestPhoneCode requestCode;
  final VerifyPhoneCode verifyCode;

  /// Called once the tokens are stored: the app moves to its signed-in state.
  final Future<void> Function() onSignedIn;

  /// Called when the browser flow is the right fallback.
  final Future<void> Function() onBrowserFallback;
  final DateTime Function() _now;

  PhoneSignInPhase _phase = PhoneSignInPhase.phone;
  String? _phone;
  NativePhoneChallenge? _challenge;
  NativeSignInError? _phoneError;
  NativeSignInError? _codeError;
  String? _lastError;
  bool _busy = false;
  bool _disposed = false;

  PhoneSignInPhase get phase => _phase;

  /// The number the code was sent to (E.164).
  String? get phone => _phone;
  NativePhoneChallenge? get challenge => _challenge;
  NativeSignInError? get phoneError => _phoneError;
  NativeSignInError? get codeError => _codeError;

  /// Short technical text (never a number, code or token) for the failed state.
  String? get lastError => _lastError;
  bool get busy => _busy;

  /// The code is gone for good: ask for a new one.
  bool get codeDead => _codeError == NativeSignInError.expired || _codeError == NativeSignInError.tooManyAttempts;

  /// Seconds until the server accepts a new code request (0 = now).
  int get resendSeconds {
    final c = _challenge;
    if (c == null) return 0;
    final ms = c.resendAt.difference(_now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _set(PhoneSignInPhase p) {
    _phase = p;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Screen 1 -> 2: validates the number locally (convenience only) and asks the server to send the SMS.
  Future<void> submitPhone(String raw) async {
    if (_busy) return;
    final phone = normalizePhone(raw);
    _phoneError = null;
    _codeError = null;
    if (phone == null) {
      _phoneError = NativeSignInError.invalidPhone;
      _notify();
      return;
    }
    _phone = phone;
    await _request(phone, resend: false);
  }

  /// A new code for the same number. Refused locally while the server's resend wait runs (the server enforces it anyway).
  Future<void> resendCode() async {
    final phone = _phone;
    if (_busy || phone == null || resendSeconds > 0) return;
    await _request(phone, resend: true);
  }

  Future<void> _request(String phone, {required bool resend}) async {
    _busy = true;
    if (!resend) _set(PhoneSignInPhase.sendingCode);
    var next = PhoneSignInPhase.codeEntry;
    var browser = false;
    try {
      _challenge = await requestCode(phone);
      if (resend) _codeError = null;
    } on NativeSignInException catch (e) {
      _logFailure('request', e);
      if (e.needsBrowser) {
        browser = true;
      } else if (resend) {
        _codeError = e.kind;
      } else {
        _phoneError = e.kind;
        next = PhoneSignInPhase.phone;
      }
    } on Object catch (e) {
      _lastError = e.runtimeType.toString();
      next = PhoneSignInPhase.failed;
    } finally {
      _busy = false;
    }
    if (browser) return _fallToBrowser();
    _set(next);
  }

  /// Screen 2: sends the typed code and, when it is right, completes the sign-in.
  Future<void> submitCode(String code) async {
    final ch = _challenge;
    if (_busy || ch == null || codeDead) return;
    final clean = code.trim();
    if (!RegExp(r'^\d{4,10}$').hasMatch(clean) || clean.length != ch.codeLength) {
      _codeError = NativeSignInError.invalidCode;
      _notify();
      return;
    }
    _busy = true;
    _codeError = null;
    _set(PhoneSignInPhase.verifying);
    var next = PhoneSignInPhase.codeEntry;
    var browser = false;
    var signedIn = false;
    try {
      await verifyCode(ch, clean);
      _challenge = null;
      _phone = null;
      signedIn = true;
    } on NativeSignInException catch (e) {
      _logFailure('verify', e);
      if (e.needsBrowser) {
        browser = true;
      } else {
        _codeError = e.kind;
      }
    } on LoginFailedException catch (e) {
      _lastError = e.reason;
      next = PhoneSignInPhase.failed;
    } on Object catch (e) {
      _lastError = e.runtimeType.toString();
      next = PhoneSignInPhase.failed;
    } finally {
      _busy = false;
    }
    if (browser) return _fallToBrowser();
    if (signedIn) {
      _set(PhoneSignInPhase.phone);
      await onSignedIn();
      return;
    }
    _set(next);
  }

  /// Back from the code screen to the phone screen.
  void editPhone() {
    if (_busy) return;
    _challenge = null;
    _codeError = null;
    _set(PhoneSignInPhase.phone);
  }

  /// From the failed state: start again from the phone screen.
  void retry() {
    if (_busy) return;
    _challenge = null;
    _codeError = null;
    _phoneError = null;
    _set(PhoneSignInPhase.phone);
  }

  /// One logcat line (tag `flutter`) for a refused step, so a DEV capture can tell a timeout from a 400 or a 502. The detail is a
  /// status, an error code or an exception type: never a number, a code or a token.
  void _logFailure(String step, NativeSignInException e) {
    debugPrint('zangar-signin $step failed: ${e.kind.name}${e.detail == null ? '' : ' (${e.detail})'}');
  }

  Future<void> _fallToBrowser() async {
    _challenge = null;
    _codeError = null;
    _set(PhoneSignInPhase.phone);
    await onBrowserFallback();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
