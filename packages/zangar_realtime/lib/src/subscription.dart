import 'dart:async';

import 'signal.dart';

const _refreshZone = #zangarRealtimeRefresh;

/// True inside work the channel started by itself (a signal, a resync or a poll), not something the person did. An app
/// with an idle timeout must not count requests made here as activity.
bool get isRealtimeRefresh => Zone.current[_refreshZone] == true;

/// Runs [action] marked as background work, including everything it awaits or starts.
Future<T> asRealtimeRefresh<T>(Future<T> Function() action) => runZoned(action, zoneValues: {_refreshZone: true});

/// A screen's interest in signals. Bursts are folded into one reload, and reloads never overlap: a signal that arrives
/// while one runs causes exactly one more.
class RealtimeSubscription {
  RealtimeSubscription({
    required Stream<RealtimeSignal> signals,
    required this.topics,
    required this.onRefresh,
    this.bookingId,
    this.debounce = const Duration(milliseconds: 300),
  }) {
    _subscription = signals.listen(_onSignal);
  }

  final Set<String> topics;

  /// When set, only signals of this order (and resyncs) count.
  final String? Function()? bookingId;
  final Future<void> Function() onRefresh;
  final Duration debounce;

  late final StreamSubscription<RealtimeSignal> _subscription;
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  bool _cancelled = false;

  bool matches(RealtimeSignal signal) {
    if (signal.topic == RealtimeTopics.refresh) return true;
    if (!topics.contains(signal.topic)) return false;
    final wanted = bookingId?.call();
    return wanted == null || signal.bookingId == null || signal.bookingId == wanted;
  }

  void _onSignal(RealtimeSignal signal) {
    if (_cancelled || !matches(signal)) return;
    _timer ??= Timer(debounce, _run);
  }

  Future<void> _run() async {
    _timer = null;
    if (_cancelled) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await asRealtimeRefresh(onRefresh);
      } while (_again && !_cancelled);
    } catch (_) {
      // A failed silent reload keeps what is on screen; the next signal or poll tries again.
    } finally {
      _running = false;
    }
  }

  void cancel() {
    _cancelled = true;
    _timer?.cancel();
    _timer = null;
    unawaited(_subscription.cancel());
  }
}
