import 'pkce.dart';

/// Why a native phone sign-in step failed. The server decides every rule (code check, expiry, attempt and resend limits); the
/// app only reports what the server answered.
enum NativeSignInError {
  /// 400 invalid_phone: the number is not an acceptable phone number.
  invalidPhone,

  /// 401 invalid: wrong code (or unknown number: the server never says which). The attempt stays alive until its budget is spent.
  invalidCode,

  /// 410 expired: the code or the attempt is gone. Ask for a new code.
  expired,

  /// 429 too_many_attempts: the attempt budget is spent. Ask for a new code (subject to resend limits).
  tooManyAttempts,

  /// 429 rate_limited: too many SMS for this number or network. Try later.
  rateLimited,

  /// 503 delivery_failed: the SMS could not be handed to the provider.
  deliveryFailed,

  /// 409 use_browser: this account needs a step the native screens cannot show (required action, consent). Use the browser flow.
  useBrowser,

  /// 404: native sign-in is not enabled on this server. Use the browser flow.
  unavailable,

  /// Network failure, timeout or an unexpected answer. Nothing was changed on the device.
  network,
}

class NativeSignInException implements Exception {
  NativeSignInException(this.kind, [this.detail]);
  final NativeSignInError kind;

  /// Short technical text: never contains a phone number, a code or a token.
  final String? detail;

  /// True when the browser flow is the right fallback.
  bool get needsBrowser =>
      kind == NativeSignInError.useBrowser ||
      kind == NativeSignInError.unavailable;

  @override
  String toString() =>
      'NativeSignInException($kind${detail == null ? '' : ', $detail'})';
}

/// One SMS code request. Holds the PKCE material of THIS attempt; a new request makes a new one. Treat [pkce] as internal.
class NativePhoneChallenge {
  NativePhoneChallenge({
    required this.txn,
    required this.codeLength,
    required this.resendAfter,
    required this.expiresIn,
    required this.cooldown,
    required this.pkce,
    required this.sentAt,
  });

  /// Opaque server handle binding phone, client, redirect and PKCE of this attempt.
  final String txn;
  final int codeLength;
  final Duration resendAfter;
  final Duration expiresIn;

  /// True when the server did not send a new SMS because the previous one is still within the resend cooldown.
  final bool cooldown;
  final PkceSession pkce;
  final DateTime sentAt;

  DateTime get resendAt => sentAt.add(resendAfter);
  DateTime get expiresAt => sentAt.add(expiresIn);
}
