import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/auth/phone.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

/// Native phone sign-in on top of the REAL shared SDK: phone screen -> SMS request -> code screen -> session. Only the network, the
/// browser and the clock are fake. The server rules (expiry, attempts, resend limits) are tested in platform/identity.
void main() {
  late DateTime now;
  Harness harness() {
    now = DateTime.utc(2026, 12, 5, 10);
    return Harness(clock: () => now);
  }

  test('phone -> code -> signed in: no browser, standard token exchange, session stored, number forgotten', () async {
    final h = harness();
    await h.controller.bootstrap();

    await h.controller.submitPhone('8 701 999 00 01');
    expect(h.controller.phase, SignInPhase.codeEntry);
    expect(h.controller.phone, '+77019990001');
    expect(h.idp.nativeRequests.single['phone'], '+77019990001');
    expect(h.idp.nativeRequests.single['client_id'], 'zangar-client');
    expect(h.idp.nativeRequests.single['redirect_uri'], 'zangar://callback');
    expect(h.idp.nativeRequests.single.containsKey('client_secret'), isFalse);

    await h.controller.submitCode('123456');
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(
      h.browser.calls,
      0,
      reason: 'the whole sign-in happened inside the app',
    );
    expect(await h.store.read('zangar.identity.session'), isNotNull);
    expect(h.idp.tokenBodies.single['code'], 'native-code');
    expect(h.idp.tokenBodies.single.containsKey('client_secret'), isFalse);
    expect(h.controller.phone, isNull);
    expect(h.controller.challenge, isNull);
  });

  test('the number is checked locally first: nothing is sent for an impossible number', () async {
    final h = harness();
    await h.controller.bootstrap();
    await h.controller.submitPhone('12');
    expect(h.controller.phase, SignInPhase.signedOut);
    expect(h.controller.phoneError, NativeSignInError.invalidPhone);
    expect(h.idp.requests, isEmpty);
    expect(h.idp.nativeRequests, isEmpty);
  });

  test('normalizePhone understands local formats and refuses garbage', () {
    for (final raw in [
      '+7 (701) 999-00-01',
      '8 701 999 00 01',
      '7 701 999 00 01',
      '701 999 00 01',
      '+77019990001',
    ]) {
      expect(normalizePhone(raw), '+77019990001', reason: raw);
    }
    expect(normalizePhone('+44 20 7946 0958'), '+442079460958');
    for (final bad in ['', '123', 'abc', '+0123456789', '70199900011234567']) {
      expect(normalizePhone(bad), isNull, reason: bad);
    }
    expect(maskPhone('+77019990001'), isNot(contains('9990')));
    expect(maskPhone('+77019990001'), endsWith('01'));
  });

  test('Identity is woken before the SMS is requested', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    final probe = h.idp.requests.indexWhere(
      (r) => r.contains('openid-configuration'),
    );
    final request = h.idp.requests.indexWhere(
      (r) => r.contains('/zangar-native-auth/otp/request'),
    );
    expect(probe, greaterThanOrEqualTo(0));
    expect(request, greaterThan(probe));
  });

  test('two taps on "Get code" send one SMS request', () async {
    final h = harness();
    final a = h.controller.submitPhone('7019990001');
    final b = h.controller.submitPhone('7019990001'); // ignored
    await Future.wait([a, b]);
    expect(h.idp.nativeRequests, hasLength(1));
  });

  test('a wrong code keeps the attempt: the user fixes it and signs in; no token request happened for the wrong one', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    await h.controller.submitCode('000000');
    expect(h.controller.phase, SignInPhase.codeEntry);
    expect(h.controller.codeError, NativeSignInError.invalidCode);
    expect(h.controller.codeDead, isFalse);
    expect(h.idp.tokenBodies, isEmpty);
    await h.controller.submitCode('123456');
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(h.controller.codeError, isNull);
  });

  test('a code of the wrong length is refused locally without spending a server attempt', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    await h.controller.submitCode('123');
    expect(h.controller.codeError, NativeSignInError.invalidCode);
    expect(h.idp.nativeVerifies, isEmpty);
  });

  test('expired or exhausted code: typing is blocked, only a new code helps; resend waits for the server cooldown', () async {
    for (final (status, error, kind) in [
      (410, 'expired', NativeSignInError.expired),
      (429, 'too_many_attempts', NativeSignInError.tooManyAttempts),
    ]) {
      final h = harness();
      await h.controller.submitPhone('7019990001');
      h.idp.nativeVerifyStatus = status;
      h.idp.nativeVerifyError = error;
      await h.controller.submitCode('123456');
      expect(h.controller.codeError, kind);
      expect(h.controller.codeDead, isTrue);
      final sent = h.idp.nativeVerifies.length;
      await h.controller.submitCode('123456'); // ignored: the code is dead
      expect(h.idp.nativeVerifies.length, sent);

      expect(h.controller.resendSeconds, 60);
      await h.controller
          .resendCode(); // still inside the cooldown: ignored locally
      expect(h.idp.nativeRequests, hasLength(1));

      now = now.add(const Duration(seconds: 61));
      expect(h.controller.resendSeconds, 0);
      h.idp.nativeVerifyStatus = 0;
      await h.controller.resendCode();
      expect(h.idp.nativeRequests, hasLength(2));
      expect(h.controller.codeError, isNull);
      expect(h.controller.phase, SignInPhase.codeEntry);
      await h.controller.submitCode('123456');
      expect(h.controller.phase, SignInPhase.signedIn);
    }
  });

  test('every request carries fresh PKCE material, so a resend cannot be completed with an older attempt', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    final first = h.idp.nativeRequests.single;
    now = now.add(const Duration(seconds: 61));
    await h.controller.resendCode();
    final second = h.idp.nativeRequests.last;
    expect(second['code_challenge'], isNot(first['code_challenge']));
    expect(second['state'], isNot(first['state']));
    expect(second['nonce'], isNot(first['nonce']));
  });

  test('rate limit or delivery failure on the phone screen: back to the phone screen with a reason, never the browser', () async {
    for (final (status, error, kind) in [
      (429, 'rate_limited', NativeSignInError.rateLimited),
      (503, 'delivery_failed', NativeSignInError.deliveryFailed),
    ]) {
      final h = harness();
      h.idp.nativeRequestStatus = status;
      h.idp.nativeRequestError = error;
      await h.controller.submitPhone('7019990001');
      expect(h.controller.phase, SignInPhase.signedOut);
      expect(h.controller.phoneError, kind);
      expect(h.browser.calls, 0);
    }
  });

  test('"Change number" goes back to the phone screen and forgets the pending code', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    h.controller.editPhone();
    expect(h.controller.phase, SignInPhase.signedOut);
    expect(h.controller.challenge, isNull);
  });

  test('native sign-in not enabled on the server (404): announced browser fallback, sign-in still works', () async {
    final h = harness();
    h.idp.nativeEnabled = false;
    await h.controller.submitPhone('7019990001');
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(h.controller.browserFallback, isTrue);
    expect(h.browser.calls, 1);
  });

  test('an account that needs a browser step (409 use_browser at verify) falls back to the browser, announced', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    h.idp.nativeVerifyStatus = 409;
    h.idp.nativeVerifyError = 'use_browser';
    await h.controller.submitCode('123456');
    expect(h.controller.browserFallback, isTrue);
    expect(h.browser.calls, 1);
    expect(h.controller.phase, SignInPhase.signedIn);
  });

  test('logout clears everything native; the next sign-in starts from the phone screen', () async {
    final h = harness();
    await h.controller.submitPhone('7019990001');
    await h.controller.submitCode('123456');
    await h.controller.logout();
    expect(h.controller.phase, SignInPhase.signedOut);
    expect(h.controller.phone, isNull);
    expect(h.idp.logoutCount, 1);
  });

  test(
    'sleeping Identity: cancel during the wait stops before any SMS request',
    () async {
      final h = harness();
      h.idp.probeGate = Completer<void>();
      final f = h.controller.submitPhone('7019990001');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      h.controller.cancel();
      await f;
      expect(h.controller.phase, SignInPhase.signedOut);
      expect(h.idp.nativeRequests, isEmpty);
    },
  );
}
