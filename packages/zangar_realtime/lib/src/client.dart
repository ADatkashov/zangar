import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'signal.dart';
import 'socket.dart';
import 'subscription.dart';

/// Returns a usable access token, renewing it when needed.
typedef RealtimeToken = Future<String> Function({bool forceRefresh});

/// An authorized GET through the app's own session.
typedef RealtimeGet = Future<http.Response> Function(Uri url);

enum RealtimeEventKind { ready, reconnect, timeout, unauthorized, closed, replay, reset, poll }

typedef RealtimeObserver = void Function(RealtimeEventKind kind, Duration elapsed);

class RealtimeConfig {
  const RealtimeConfig({required this.socketUrl, required this.replayUrl, this.token, this.get, this.observer});

  /// `http(s)` becomes `ws(s)`, so an https service is always reached over TLS.
  factory RealtimeConfig.forService(
    String serviceUrl, {
    required String replayPath,
    RealtimeToken? token,
    RealtimeGet? get,
    RealtimeObserver? observer,
  }) {
    final base = Uri.parse(serviceUrl);
    final secure = base.scheme == 'https' || base.scheme == 'wss';
    return RealtimeConfig(
      socketUrl: base.replace(scheme: secure ? 'wss' : 'ws', path: '/ws', query: null),
      replayUrl: base.replace(path: replayPath, query: null),
      token: token,
      get: get,
      observer: observer,
    );
  }

  final Uri socketUrl;
  final Uri replayUrl;

  /// Null where the server side of the app adds the token itself (Control Web).
  final RealtimeToken? token;
  final RealtimeGet? get;
  final RealtimeObserver? observer;
}

/// Delays between attempts: 1 s doubling to a minute, spread so that many apps do not return in one instant.
class RealtimeBackoff {
  RealtimeBackoff({this.base = const Duration(seconds: 1), this.max = const Duration(seconds: 60), Random? random})
    : _random = random ?? Random();

  final Duration base;
  final Duration max;
  final Random _random;

  Duration delay(int attempt) {
    final ceiling = min(base.inMilliseconds * pow(2, min(attempt, 16)).toInt(), max.inMilliseconds);
    return Duration(milliseconds: ceiling ~/ 2 + _random.nextInt(ceiling ~/ 2 + 1));
  }
}

/// One per app. Connects only between [start] and [stop] and only in the foreground.
class RealtimeClient {
  RealtimeClient(
    this.config, {
    RealtimeSocket Function()? socket,
    RealtimeBackoff? backoff,
    this.pollInterval = const Duration(seconds: 20),
    this.connectTimeout = const Duration(seconds: 15),
    this.renewBefore = const Duration(seconds: 45),
    this.replayTimeout = const Duration(seconds: 30),
    DateTime Function()? now,
  }) : _socketFactory = socket ?? StompRealtimeSocket.new,
       _backoff = backoff ?? RealtimeBackoff(),
       _now = now ?? DateTime.now;

  final RealtimeConfig config;
  final Duration pollInterval;
  final Duration connectTimeout;
  final Duration renewBefore;
  /// A replay that never answers must not keep the screens stale: the socket already counts as connected, so polling is off.
  final Duration replayTimeout;
  final RealtimeSocket Function() _socketFactory;
  final RealtimeBackoff _backoff;
  final DateTime Function() _now;

  final _signals = StreamController<RealtimeSignal>.broadcast(sync: true);
  final _connected = ValueNotifier<bool>(false);
  final _seen = <int>{};

  RealtimeSocket? _socket;
  Timer? _retry, _watchdog, _renew, _poll;
  String? _cursor;
  int _attempt = 0;

  /// Bumped by every teardown, so late callbacks of an older connection are ignored.
  int _generation = 0;
  bool _started = false;
  bool _paused = false;
  bool _disposed = false;

  Stream<RealtimeSignal> get signals => _signals.stream;

  /// True while the server has confirmed the subscription.
  ValueListenable<bool> get connected => _connected;

  bool get isStarted => _started;

  RealtimeSubscription subscribe({
    required Set<String> topics,
    required Future<void> Function() onRefresh,
    String? Function()? bookingId,
    Duration debounce = const Duration(milliseconds: 300),
  }) => RealtimeSubscription(
    signals: signals,
    topics: topics,
    onRefresh: onRefresh,
    bookingId: bookingId,
    debounce: debounce,
  );

  /// Call when somebody is signed in. Safe to call again.
  void start() {
    if (_disposed || _started) return;
    _started = true;
    _schedulePoll();
    if (!_paused) unawaited(_connect());
  }

  /// Sign-out or another user: drops the socket and forgets everything about the previous person.
  void stop() {
    _started = false;
    _teardown();
    _poll?.cancel();
    _cursor = null;
    _seen.clear();
    _attempt = 0;
  }

  /// The app went to the background: no socket, no timers. Push notifications take over.
  void pause() {
    if (_paused) return;
    _paused = true;
    _teardown();
    _poll?.cancel();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    if (!_started) return;
    _attempt = 0;
    _schedulePoll();
    unawaited(_connect());
  }

  void dispose() {
    stop();
    _disposed = true;
    unawaited(_signals.close());
    _connected.dispose();
  }

  void _teardown() {
    _generation++;
    _retry?.cancel();
    _watchdog?.cancel();
    _renew?.cancel();
    final socket = _socket;
    _socket = null;
    socket?.close();
    if (!_disposed) _connected.value = false;
  }

  final _attemptTime = Stopwatch();

  void _observe(RealtimeEventKind kind, [Duration elapsed = Duration.zero]) {
    try {
      config.observer?.call(kind, elapsed);
    } catch (_) {
      // Optional diagnostics must never change the reconnect or replay path.
    }
  }

  Future<void> _connect() async {
    _attemptTime..reset()..start();
    _teardown();
    final generation = _generation;
    String? token;
    try {
      token = await config.token?.call(forceRefresh: false);
    } catch (_) {
      // Offline or signed out. A signed-out app calls stop(); otherwise try again later.
      if (generation == _generation) _reconnectLater();
      return;
    }
    if (generation != _generation) return;
    final socket = _socketFactory();
    _socket = socket;
    _watchdog = Timer(connectTimeout, () {
      if (generation != _generation) return;
      _observe(RealtimeEventKind.timeout, _attemptTime.elapsed);
      _reconnectLater();
    });
    socket.open(
      url: config.socketUrl,
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
      onConnected: () {},
      onMessage: (body) {
        if (generation == _generation) _onMessage(body);
      },
      onClosed: (reason) {
        if (generation != _generation) return;
        _observe(reason == 'unauthorized' ? RealtimeEventKind.unauthorized : RealtimeEventKind.closed);
        // The server refused the token: the next attempt asks for a new one.
        if (reason == 'unauthorized') unawaited(_forceToken());
        _reconnectLater();
      },
    );
  }

  Future<void> _forceToken() async {
    try {
      await config.token?.call(forceRefresh: true);
    } catch (_) {
      // The session reports its own expiry to the app.
    }
  }

  void _reconnectLater() {
    _teardown();
    if (!_started || _paused) return;
    _observe(RealtimeEventKind.reconnect);
    _retry = Timer(_backoff.delay(_attempt++), () => unawaited(_connect()));
  }

  void _onMessage(String body) {
    RealtimeSignal? signal;
    try {
      signal = RealtimeSignal.tryParse(jsonDecode(body));
    } on FormatException {
      return;
    }
    if (signal == null) return;
    if (signal.topic == RealtimeTopics.session) {
      if (signal.action == 'ready') _onReady();
      return;
    }
    _emit(signal);
  }

  void _onReady() {
    _attemptTime.stop();
    _observe(RealtimeEventKind.ready, _attemptTime.elapsed);
    _watchdog?.cancel();
    _attempt = 0;
    _connected.value = true;
    unawaited(_catchUp(resync: true));
    unawaited(_scheduleRenewal(_generation));
  }

  void _emit(RealtimeSignal signal) {
    final id = signal.id;
    if (id != null) {
      if (!_seen.add(id)) return;
      if (_seen.length > 500) _seen.remove(_seen.first);
    }
    if (!_signals.isClosed) _signals.add(signal);
  }

  /// Replays what was missed since the cursor. [resync]: without a cursor, or when the gap cannot be replayed,
  /// tells every open screen to re-read.
  Future<void> _catchUp({required bool resync}) async {
    final get = config.get;
    final generation = _generation;
    final cursor = _cursor;
    var known = false;
    if (get != null) {
      try {
        final url = cursor == null ? config.replayUrl : config.replayUrl.replace(queryParameters: {'cursor': cursor});
        final elapsed = Stopwatch()..start();
        final response = await asRealtimeRefresh(() => get(url)).timeout(replayTimeout);
        if (generation != _generation) return;
        if (response.statusCode == 200) {
          final page = jsonDecode(response.body) as Map<String, dynamic>;
          _cursor = page['cursor'] as String?;
          known = cursor != null && page['reset'] != true;
          if (cursor != null) _observe(known ? RealtimeEventKind.replay : RealtimeEventKind.reset, elapsed.elapsed);
          if (known) {
            for (final raw in page['events'] as List<dynamic>) {
              final signal = RealtimeSignal.tryParse(raw);
              if (signal != null) _emit(signal);
            }
          }
        }
      } catch (_) {
        if (generation != _generation) return;
      }
    }
    if (!known && resync) _emit(const RealtimeSignal.refresh());
  }

  /// Sends a fresh token before the current one runs out, so the socket is not cut every few minutes.
  Future<void> _scheduleRenewal(int generation) async {
    final token = config.token;
    if (token == null) {
      // The server side renews the token; only the replay cursor has to keep moving.
      _renew = Timer(const Duration(minutes: 4), () {
        if (generation != _generation) return;
        unawaited(_catchUp(resync: false));
        unawaited(_scheduleRenewal(generation));
      });
      return;
    }
    String current;
    try {
      current = await token(forceRefresh: false);
    } catch (_) {
      return;
    }
    if (generation != _generation) return;
    var wait = (_expiry(current)?.difference(_now()) ?? const Duration(minutes: 4)) - renewBefore;
    if (wait < const Duration(seconds: 5)) wait = const Duration(seconds: 5);
    _renew = Timer(wait, () async {
      try {
        final fresh = await token(forceRefresh: true);
        if (generation != _generation) return;
        _socket?.send('/app/session.refresh', {'Authorization': 'Bearer $fresh'});
        // Also moves the replay cursor forward while the connection is healthy.
        unawaited(_catchUp(resync: false));
        unawaited(_scheduleRenewal(generation));
      } catch (_) {
        // The server closes the socket at expiry and the normal reconnect follows.
      }
    });
  }

  static DateTime? _expiry(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;
    try {
      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map<String, dynamic>;
      final seconds = claims['exp'];
      return seconds is int ? DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true) : null;
    } on FormatException {
      return null;
    }
  }

  /// While the socket is down, screens still refresh, only more slowly.
  void _schedulePoll() {
    _poll?.cancel();
    if (pollInterval == Duration.zero) return;
    _poll = Timer.periodic(pollInterval, (_) {
      if (!_connected.value) {
        _observe(RealtimeEventKind.poll);
        _emit(const RealtimeSignal.refresh('poll'));
      }
    });
  }
}
