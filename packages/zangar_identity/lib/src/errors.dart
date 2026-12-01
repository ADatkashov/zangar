/// The session can no longer be refreshed (revoked, expired, rotated away): the user must sign in again.
class SessionExpiredException implements Exception {
  @override
  String toString() => 'SessionExpiredException';
}

/// Network or server trouble while refreshing. The stored session is kept: retry later; do NOT sign the user out.
class IdentityNetworkException implements Exception {
  IdentityNetworkException(this.message);
  final String message;
  @override
  String toString() => 'IdentityNetworkException($message)';
}

/// The login callback failed validation (state/nonce/issuer/audience mismatch, error response, missing code).
class LoginFailedException implements Exception {
  LoginFailedException(this.reason);
  final String reason;
  @override
  String toString() => 'LoginFailedException($reason)';
}

/// The user closed the system browser without completing sign-in.
class LoginCancelledException implements Exception {
  @override
  String toString() => 'LoginCancelledException';
}
