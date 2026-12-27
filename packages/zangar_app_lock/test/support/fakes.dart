/// Test doubles of the app lock, shared by the package and the four apps. Never used by application code.
library;

import 'dart:async';
import 'dart:convert';

import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// A device whose fingerprint reader answers what the test tells it to.
class FakeBiometrics implements Biometrics {
  bool isAvailable = true;
  BiometricResult result = BiometricResult.success;
  bool? enrolment = true;
  int prompts = 0;
  int cleared = 0;

  /// Holds the system prompt open until completed.
  Completer<void>? hold;

  @override
  Future<bool> available() async => isAvailable;
  @override
  Future<BiometricResult> authenticate(BiometricPromptText text) async {
    prompts++;
    await hold?.future;
    return result;
  }

  @override
  Future<String?> mark() async => 'marker';
  @override
  Future<bool?> check(String marker) async => enrolment;
  @override
  Future<void> clear() async => cleared++;
}

/// An unsigned token carrying only the account id.
String fakeAccessToken(String sub) => 'h.${base64Url.encode(utf8.encode(json.encode({'sub': sub}))).replaceAll('=', '')}.s';

/// Puts a signed-in session of [sub] into [store], in the SDK's storage format.
Future<void> seedSession(SecureStore store, {String sub = 'u1'}) => store.write(
      'zangar.identity.session',
      json.encode({'a': fakeAccessToken(sub), 'r': 'refresh', 'e': DateTime.utc(2035).millisecondsSinceEpoch}),
    );

/// Turns the lock on for [sub], as the app would have.
Future<void> seedAppLock(SecureStore store, {String sub = 'u1'}) => store.write('zangar.applock', json.encode({'sub': sub, 'marker': 'marker'}));
