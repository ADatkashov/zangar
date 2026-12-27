import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

export 'package:zangar_realtime/zangar_realtime.dart' show RealtimeTopics;

/// What the home screen's tiles and latest orders are made of.
const overviewTopics = {
  RealtimeTopics.order,
  RealtimeTopics.notification,
  RealtimeTopics.payment,
  RealtimeTopics.availability,
  RealtimeTopics.membership,
  RealtimeTopics.application,
};

/// Silent re-read of a screen when the server says something changed (ADR-021). [liveReload] must keep what is shown when it
/// fails and must not touch what the person is typing. Without a [RealtimeScope] above (tests, previews) nothing happens.
mixin LiveReload<T extends StatefulWidget> on State<T> {
  RealtimeClient? _client;
  RealtimeSubscription? _subscription;
  bool _missed = false;

  Set<String> get liveTopics => const {RealtimeTopics.order};

  /// Narrows order signals to one order; signals without an order id still count.
  String? get liveBookingId => null;

  /// True while an action of the person is in flight: the reload waits until it ends.
  bool get liveBusy => false;

  Future<void> liveReload();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final client = RealtimeScope.of(context);
    if (client == _client) return;
    _client = client;
    _subscription?.cancel();
    _subscription = client?.subscribe(topics: liveTopics, bookingId: () => liveBookingId, onRefresh: _reload);
  }

  Future<void> _reload() async {
    if (!mounted) return;
    if (liveBusy) {
      _missed = true;
      return;
    }
    await liveReload();
  }

  /// Holds back a reload whose answer arrived while an action was running.
  void liveMissed() => _missed = true;

  /// Every action ends with a [setState]: the held back reload runs then.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_missed && !liveBusy) {
      _missed = false;
      scheduleMicrotask(() => unawaited(_reload().catchError((Object _) {})));
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
