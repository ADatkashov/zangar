import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zangar_identity/zangar_identity.dart';

final _probe = Uri.parse('https://id.example/realms/r/.well-known/openid-configuration');

IdentityWarmUp _warm(MockClient c, {ColdStartPolicy policy = const ColdStartPolicy()}) =>
    IdentityWarmUp(probe: _probe, httpClient: c, policy: policy, delay: (_) async {});

void main() {
  test('awake service: one request, ready', () async {
    var n = 0;
    final w = _warm(MockClient((_) async {
      n++;
      return http.Response('{}', 200);
    }));
    await w.ensureAwake();
    expect(n, 1);
  });

  test('sleeping service: retries with backoff then succeeds', () async {
    var n = 0;
    final w = _warm(MockClient((_) async {
      n++;
      return n < 3 ? http.Response('', 503) : http.Response('{}', 200);
    }));
    final phases = <WarmUpPhase>[];
    w.status.listen((s) => phases.add(s.phase));
    await w.ensureAwake();
    await Future<void>.delayed(Duration.zero);
    expect(n, 3);
    expect(phases, contains(WarmUpPhase.waking));
    expect(phases.last, WarmUpPhase.ready);
  });

  test('never retries forever: bounded attempts then IdentityUnavailableException', () async {
    var n = 0;
    final w = _warm(MockClient((_) async {
      n++;
      return http.Response('', 503);
    }), policy: const ColdStartPolicy(maxAttempts: 4));
    await expectLater(w.ensureAwake(), throwsA(isA<IdentityUnavailableException>()));
    expect(n, 4);
  });

  test('cancel stops the wait', () async {
    final gate = Completer<http.Response>();
    final w = _warm(MockClient((_) => gate.future));
    final token = CancelToken();
    final f = w.ensureAwake(cancel: token);
    token.cancel();
    await expectLater(f, throwsA(isA<WarmUpCancelledException>()));
  });

  test('backoff is exponential and capped', () {
    const p = ColdStartPolicy();
    expect(p.backoff(1), const Duration(seconds: 2));
    expect(p.backoff(2), const Duration(seconds: 4));
    expect(p.backoff(3), const Duration(seconds: 8));
    expect(p.backoff(10), p.maxBackoff);
  });

  test('first attempt gets the larger timeout, still bounded', () {
    const p = ColdStartPolicy();
    expect(p.firstAttemptTimeout, greaterThan(const Duration(seconds: 100)));
    expect(p.firstAttemptTimeout, lessThanOrEqualTo(p.totalBudget));
  });

  test('messages localized RU/KK/EN with English fallback', () {
    expect(ColdStartMessages.of('ru-RU', WarmUpPhase.waking), contains('просыпается'));
    expect(ColdStartMessages.of('kk', WarmUpPhase.waking), contains('оянуда'));
    expect(ColdStartMessages.of('en', WarmUpPhase.waking), contains('waking up'));
    expect(ColdStartMessages.of('de', WarmUpPhase.waking), contains('waking up'));
  });

  group('OtpSendGuard', () {
    test('blocks a second send in flight and during cooldown', () async {
      var t = DateTime(2026, 12, 3, 12);
      final g = OtpSendGuard(now: () => t);
      final gate = Completer<int>();
      final first = g.run(() => gate.future);
      expect(await g.run(() async => 2), isNull); // in flight
      gate.complete(1);
      expect(await first, 1);
      expect(await g.run(() async => 3), isNull); // cooldown
      t = t.add(const Duration(seconds: 61));
      expect(await g.run(() async => 4), 4);
    });

    test('a thrown send does not start the cooldown', () async {
      final g = OtpSendGuard();
      await expectLater(g.run<int>(() async => throw StateError('x')), throwsStateError);
      expect(g.canSend, isTrue);
    });
  });
}
