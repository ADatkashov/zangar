import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

/// How a biometric check ended.
enum BiometricResult { success, failed, cancelled, lockedOut, notEnrolled, unavailable }

/// The words of the system prompt, in the app's language.
class BiometricPromptText {
  const BiometricPromptText({required this.reason, required this.title, required this.cancel});
  final String reason;
  final String title;
  final String cancel;
}

/// The device side of the lock. [DeviceBiometrics] is the real one; tests replace it.
abstract interface class Biometrics {
  /// A fingerprint or face is enrolled and this system version can use it.
  Future<bool> available();

  /// Shows the system prompt. Biometrics only: the screen-lock PIN does not open the app.
  Future<BiometricResult> authenticate(BiometricPromptText text);

  /// A marker of the biometrics enrolled now, or null when it cannot be made.
  Future<String?> mark();

  /// Whether [marker] still matches. False: enrolment changed. Null: cannot tell right now.
  Future<bool?> check(String marker);

  Future<void> clear();
}

class DeviceBiometrics implements Biometrics {
  DeviceBiometrics({LocalAuthentication? auth, this._channel = const MethodChannel('kz.zangar/app_lock')}) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;
  final MethodChannel _channel;

  @override
  Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('supported') == true &&
          await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Object {
      return false;
    }
  }

  @override
  Future<BiometricResult> authenticate(BiometricPromptText text) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: text.reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
        authMessages: [
          AndroidAuthMessages(signInTitle: text.title, cancelButton: text.cancel),
          const IOSAuthMessages(localizedFallbackTitle: ''),
        ],
      );
      return ok ? BiometricResult.success : BiometricResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.authInProgress =>
          BiometricResult.cancelled,
        LocalAuthExceptionCode.temporaryLockout || LocalAuthExceptionCode.biometricLockout => BiometricResult.lockedOut,
        LocalAuthExceptionCode.noBiometricsEnrolled || LocalAuthExceptionCode.noCredentialsSet => BiometricResult.notEnrolled,
        _ => BiometricResult.unavailable,
      };
    } on Object {
      return BiometricResult.unavailable;
    }
  }

  @override
  Future<String?> mark() async {
    try {
      return await _channel.invokeMethod<String>('mark');
    } on Object {
      return null;
    }
  }

  @override
  Future<bool?> check(String marker) async {
    try {
      return await _channel.invokeMethod<bool>('check', {'marker': marker});
    } on Object {
      return null;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clear');
    } on Object {
      // The setting is removed anyway.
    }
  }
}
