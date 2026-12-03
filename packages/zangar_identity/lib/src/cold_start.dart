import 'dart:async';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Identity runs on a free tier that sleeps when idle; the first request after a pause can take up to ~100 s. This file holds
/// everything the app needs to handle that honestly: a bounded wake-up wait, backoff, cancellation, localized texts and a guard
/// against sending an OTP twice.

/// Thrown when Identity stays unreachable for the whole wake-up budget. The stored session is NOT touched.
class IdentityUnavailableException implements Exception {
  IdentityUnavailableException(this.attempts);
  final int attempts;
  @override
  String toString() => 'IdentityUnavailableException(attempts: $attempts)';
}

/// The user cancelled the wait.
class WarmUpCancelledException implements Exception {
  @override
  String toString() => 'WarmUpCancelledException';
}

class CancelToken {
  final _c = Completer<void>();
  bool get isCancelled => _c.isCompleted;
  Future<void> get whenCancelled => _c.future;
  void cancel() {
    if (!_c.isCompleted) _c.complete();
  }
}

enum WarmUpPhase { checking, waking, ready, unavailable, cancelled }

class WarmUpStatus {
  const WarmUpStatus(this.phase, {this.attempt = 0, this.elapsed = Duration.zero});
  final WarmUpPhase phase;
  final int attempt;
  final Duration elapsed;
}

/// Bounded, finite policy. No infinite retry: [maxAttempts] and [totalBudget] both apply, whichever is hit first.
class ColdStartPolicy {
  const ColdStartPolicy({
    this.firstAttemptTimeout = const Duration(seconds: 120),
    this.attemptTimeout = const Duration(seconds: 30),
    this.initialBackoff = const Duration(seconds: 2),
    this.maxBackoff = const Duration(seconds: 20),
    this.maxAttempts = 6,
    this.totalBudget = const Duration(seconds: 180),
    this.wakingAfter = const Duration(seconds: 4),
  });

  /// The first request may hit a sleeping instance: it gets a larger, but still bounded, timeout.
  final Duration firstAttemptTimeout;
  final Duration attemptTimeout;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final int maxAttempts;
  final Duration totalBudget;

  /// Show the "service is waking up" screen only if the first answer takes longer than this.
  final Duration wakingAfter;

  Duration backoff(int attempt) {
    final ms = initialBackoff.inMilliseconds * pow(2, attempt - 1).toInt();
    return Duration(milliseconds: min(ms, maxBackoff.inMilliseconds));
  }
}

/// Localized user-facing texts (RU / KK / EN). Unknown locales fall back to English.
class ColdStartMessages {
  static const _t = <String, Map<WarmUpPhase, String>>{
    'en': {
      WarmUpPhase.checking: 'Connecting…',
      WarmUpPhase.waking: 'The service is waking up. This can take up to two minutes. You can wait or cancel.',
      WarmUpPhase.ready: 'Ready',
      WarmUpPhase.unavailable: 'The service is temporarily unavailable. Your session is kept. Please try again later.',
      WarmUpPhase.cancelled: 'Cancelled',
    },
    'ru': {
      WarmUpPhase.checking: 'Подключение…',
      WarmUpPhase.waking: 'Сервис просыпается. Это может занять до двух минут. Можно подождать или отменить.',
      WarmUpPhase.ready: 'Готово',
      WarmUpPhase.unavailable: 'Сервис временно недоступен. Ваш сеанс сохранён. Повторите попытку позже.',
      WarmUpPhase.cancelled: 'Отменено',
    },
    'kk': {
      WarmUpPhase.checking: 'Қосылу…',
      WarmUpPhase.waking: 'Сервис ұйқыдан оянуда. Бұл екі минутқа дейін созылуы мүмкін. Күтуге немесе бас тартуға болады.',
      WarmUpPhase.ready: 'Дайын',
      WarmUpPhase.unavailable: 'Сервис уақытша қолжетімсіз. Сеансыңыз сақталды. Кейінірек қайталап көріңіз.',
      WarmUpPhase.cancelled: 'Бас тартылды',
    },
  };

  static String of(String locale, WarmUpPhase phase) {
    final lang = locale.toLowerCase().split(RegExp('[-_]')).first;
    return (_t[lang] ?? _t['en']!)[phase]!;
  }
}

/// Wakes Identity by probing the public OIDC discovery document. Emits [WarmUpStatus] updates for a waiting screen.
class IdentityWarmUp {
  IdentityWarmUp({
    required this.probe,
    http.Client? httpClient,
    this.policy = const ColdStartPolicy(),
    Future<void> Function(Duration)? delay,
    Stopwatch? stopwatch,
  })  : _http = httpClient ?? http.Client(),
        _delay = delay ?? Future<void>.delayed,
        _clock = stopwatch ?? Stopwatch();

  final Uri probe;
  final ColdStartPolicy policy;
  final http.Client _http;
  final Future<void> Function(Duration) _delay;
  final Stopwatch _clock;
  final _status = StreamController<WarmUpStatus>.broadcast();

  Stream<WarmUpStatus> get status => _status.stream;

  void _emit(WarmUpPhase p, int attempt) => _status.add(WarmUpStatus(p, attempt: attempt, elapsed: _clock.elapsed));

  /// Completes when Identity answers; throws [IdentityUnavailableException] after the bounded budget, or
  /// [WarmUpCancelledException] when [cancel] fires. Never retries forever.
  Future<void> ensureAwake({CancelToken? cancel}) async {
    cancel ??= CancelToken();
    _clock
      ..reset()
      ..start();
    _emit(WarmUpPhase.checking, 0);
    final wakingTimer = Timer(policy.wakingAfter, () => _emit(WarmUpPhase.waking, 1));
    try {
      for (var attempt = 1; attempt <= policy.maxAttempts; attempt++) {
        if (cancel.isCancelled) throw WarmUpCancelledException();
        final left = policy.totalBudget - _clock.elapsed;
        if (left <= Duration.zero) break;
        final base = attempt == 1 ? policy.firstAttemptTimeout : policy.attemptTimeout;
        final timeout = base < left ? base : left;
        final ok = await _raceCancel(_try(timeout), cancel);
        if (ok) {
          _emit(WarmUpPhase.ready, attempt);
          return;
        }
        if (attempt < policy.maxAttempts) {
          _emit(WarmUpPhase.waking, attempt);
          await _raceCancel(_delay(policy.backoff(attempt)), cancel);
        }
      }
      _emit(WarmUpPhase.unavailable, policy.maxAttempts);
      throw IdentityUnavailableException(policy.maxAttempts);
    } on WarmUpCancelledException {
      _emit(WarmUpPhase.cancelled, 0);
      rethrow;
    } finally {
      wakingTimer.cancel();
      _clock.stop();
    }
  }

  /// Completes with [f], or fails with [WarmUpCancelledException] as soon as [c] fires. Late results are ignored (no stray errors).
  Future<T> _raceCancel<T>(Future<T> f, CancelToken c) {
    final out = Completer<T>();
    f.then((v) {
      if (!out.isCompleted) out.complete(v);
    }, onError: (Object e, StackTrace st) {
      if (!out.isCompleted) out.completeError(e, st);
    });
    c.whenCancelled.then((_) {
      if (!out.isCompleted) out.completeError(WarmUpCancelledException());
    });
    return out.future;
  }

  Future<bool> _try(Duration timeout) async {
    try {
      final r = await _http.get(probe).timeout(timeout);
      return r.statusCode == 200;
    } on Object {
      return false; // timeout, DNS, TLS, 502/503 from the sleeping edge: all mean "not awake yet"
    }
  }

  Future<void> dispose() => _status.close();
}

/// Prevents sending the same OTP twice: a second request is refused while one is in flight and during the cooldown after a
/// successful send. The server also rate-limits; this keeps a slow cold start from turning one tap into several SMS.
class OtpSendGuard {
  OtpSendGuard({this.cooldown = const Duration(seconds: 60), DateTime Function()? now}) : _now = now ?? DateTime.now;

  final Duration cooldown;
  final DateTime Function() _now;
  bool _inFlight = false;
  DateTime? _lastSent;

  /// Remaining wait before another send is allowed (zero when allowed).
  Duration get remaining {
    final t = _lastSent;
    if (t == null) return Duration.zero;
    final left = cooldown - _now().difference(t);
    return left.isNegative ? Duration.zero : left;
  }

  bool get canSend => !_inFlight && remaining == Duration.zero;

  /// Runs [send] once. Returns null (and does nothing) when a send is in flight or cooling down. A failed send does not start the
  /// cooldown only if [send] throws before the request left the device — callers throw for that; any other result counts.
  Future<T?> run<T>(Future<T> Function() send) async {
    if (!canSend) return null;
    _inFlight = true;
    try {
      final v = await send();
      _lastSent = _now();
      return v;
    } finally {
      _inFlight = false;
    }
  }
}
