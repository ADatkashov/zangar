import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

NativePhoneChallenge challenge(DateTime now, {int resend = 60}) => NativePhoneChallenge(
      txn: 'T' * 43,
      codeLength: 6,
      resendAfter: Duration(seconds: resend),
      expiresIn: const Duration(seconds: 120),
      cooldown: false,
      pkce: PkceSession(),
      sentAt: now,
    );

void main() {
  late DateTime now;
  late List<String> events;
  Object? requestFailure;
  Object? verifyFailure;

  PhoneSignInController make() => PhoneSignInController(
        requestCode: (phone) async {
          events.add('request $phone');
          if (requestFailure != null) throw requestFailure!;
          return challenge(now);
        },
        verifyCode: (c, code) async {
          events.add('verify $code');
          if (verifyFailure != null) throw verifyFailure!;
        },
        onSignedIn: () async => events.add('signedIn'),
        onBrowserFallback: () async => events.add('browser'),
        now: () => now,
      );

  setUp(() {
    now = DateTime.utc(2026, 12, 6, 12);
    events = [];
    requestFailure = null;
    verifyFailure = null;
  });

  test('a refused request writes one diagnostic line without the number', () async {
    final lines = <String>[];
    final old = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? '');
    addTearDown(() => debugPrint = old);
    requestFailure = NativeSignInException(NativeSignInError.network, 'status 502 invalid_request');
    final c = make();
    await c.submitPhone('+7 701 999 00 03');
    expect(c.phoneError, NativeSignInError.network);
    expect(lines, ['zangar-signin request failed: network (status 502 invalid_request)']);
    expect(lines.single, isNot(contains('7019990003')));
  });

  test('a bad number never reaches the server', () async {
    final c = make();
    await c.submitPhone('123');
    expect(c.phase, PhoneSignInPhase.phone);
    expect(c.phoneError, NativeSignInError.invalidPhone);
    expect(events, isEmpty);
  });

  test('phone, then code: the right code signs in', () async {
    final c = make();
    await c.submitPhone('8 701 123 45 67');
    expect(events, ['request +77011234567']);
    expect(c.phase, PhoneSignInPhase.codeEntry);
    expect(c.phone, '+77011234567');
    await c.submitCode('123456');
    expect(events, ['request +77011234567', 'verify 123456', 'signedIn']);
  });

  test('a wrong code keeps the code screen with the server error; a short code is refused locally', () async {
    final c = make();
    await c.submitPhone('+77011234567');
    await c.submitCode('12');
    expect(c.codeError, NativeSignInError.invalidCode);
    expect(events, ['request +77011234567']);
    verifyFailure = NativeSignInException(NativeSignInError.invalidCode);
    await c.submitCode('000000');
    expect(c.phase, PhoneSignInPhase.codeEntry);
    expect(c.codeError, NativeSignInError.invalidCode);
    expect(c.codeDead, isFalse);
    expect(events.contains('signedIn'), isFalse);
  });

  test('an expired code or spent attempts kill the code until a new one is requested', () async {
    final c = make();
    await c.submitPhone('+77011234567');
    verifyFailure = NativeSignInException(NativeSignInError.tooManyAttempts);
    await c.submitCode('000000');
    expect(c.codeDead, isTrue);
    verifyFailure = null;
    await c.submitCode('123456');
    expect(events.where((e) => e.startsWith('verify')).length, 1, reason: 'a dead code is not sent again');
  });

  test('resend waits for the server cooldown', () async {
    final c = make();
    await c.submitPhone('+77011234567');
    expect(c.resendSeconds, 60);
    await c.resendCode();
    expect(events.where((e) => e.startsWith('request')).length, 1);
    now = now.add(const Duration(seconds: 61));
    expect(c.resendSeconds, 0);
    await c.resendCode();
    expect(events.where((e) => e.startsWith('request')).length, 2);
  });

  test('server refusals on the phone screen stay on it', () async {
    final c = make();
    requestFailure = NativeSignInException(NativeSignInError.rateLimited);
    await c.submitPhone('+77011234567');
    expect(c.phase, PhoneSignInPhase.phone);
    expect(c.phoneError, NativeSignInError.rateLimited);
  });

  test('use_browser and "not available" fall back to the browser flow', () async {
    for (final kind in [NativeSignInError.useBrowser, NativeSignInError.unavailable]) {
      events.clear();
      final c = make();
      requestFailure = NativeSignInException(kind);
      await c.submitPhone('+77011234567');
      expect(events, ['request +77011234567', 'browser'], reason: '$kind');
      expect(c.phase, PhoneSignInPhase.phone);
    }
  });

  test('an unexpected failure shows the failed state and retry returns to the phone screen', () async {
    final c = make();
    requestFailure = StateError('boom');
    await c.submitPhone('+77011234567');
    expect(c.phase, PhoneSignInPhase.failed);
    expect(c.lastError, 'StateError');
    c.retry();
    expect(c.phase, PhoneSignInPhase.phone);
  });

  test('editing the number goes back without a request', () async {
    final c = make();
    await c.submitPhone('+77011234567');
    c.editPhone();
    expect(c.phase, PhoneSignInPhase.phone);
    expect(events.length, 1);
  });
}
