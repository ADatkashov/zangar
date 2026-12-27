import 'dart:async';

import 'package:flutter/widgets.dart';

import 'client.dart';
import 'subscription.dart';

/// Owns the connection's lifetime for an app: on while [signedIn] and in the foreground, and offers the client to the
/// screens below. Put it above the navigator (for example in `MaterialApp.builder`). With a null [client] it is inert.
class RealtimeHost extends StatefulWidget {
  const RealtimeHost({super.key, required this.client, required this.signedIn, required this.child, this.userKey});

  final RealtimeClient? client;
  final bool signedIn;

  /// Who is signed in. A different value drops the previous person's connection, cursor and history.
  final Object? userKey;
  final Widget child;

  @override
  State<RealtimeHost> createState() => _RealtimeHostState();
}

class _RealtimeHostState extends State<RealtimeHost> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _apply();
  }

  @override
  void didUpdateWidget(RealtimeHost old) {
    super.didUpdateWidget(old);
    final switched = old.userKey != widget.userKey;
    if (old.client != widget.client) old.client?.stop();
    if (switched) widget.client?.stop();
    if (old.client != widget.client || old.signedIn != widget.signedIn || switched) _apply();
  }

  void _apply() {
    final client = widget.client;
    if (client == null) return;
    widget.signedIn ? client.start() : client.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        widget.client?.resume();
      case AppLifecycleState.paused || AppLifecycleState.detached || AppLifecycleState.hidden:
        widget.client?.pause();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.client?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RealtimeScope(client: widget.client, child: widget.child);
}

class RealtimeScope extends InheritedWidget {
  const RealtimeScope({super.key, required this.client, required super.child});

  final RealtimeClient? client;

  static RealtimeClient? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RealtimeScope>()?.client;

  @override
  bool updateShouldNotify(RealtimeScope old) => old.client != client;
}

/// Reloads the screen below when a matching signal arrives. [onRefresh] must reload silently (keep what is shown) and
/// must not overwrite what the person is typing. Without a [RealtimeScope] above it does nothing.
class RealtimeRefresh extends StatefulWidget {
  const RealtimeRefresh({
    super.key,
    required this.topics,
    required this.onRefresh,
    required this.child,
    this.bookingId,
  });

  final Set<String> topics;
  final FutureOr<void> Function() onRefresh;
  final String? bookingId;
  final Widget child;

  @override
  State<RealtimeRefresh> createState() => _RealtimeRefreshState();
}

class _RealtimeRefreshState extends State<RealtimeRefresh> {
  RealtimeClient? _client;
  RealtimeSubscription? _subscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final client = RealtimeScope.of(context);
    if (client == _client) return;
    _client = client;
    _subscription?.cancel();
    _subscription = client?.subscribe(
      topics: widget.topics,
      bookingId: () => widget.bookingId,
      // Reads the latest widget, so a rebuilt screen is reloaded, not the one first mounted.
      onRefresh: () async => await widget.onRefresh(),
    );
  }

  @override
  void didUpdateWidget(RealtimeRefresh old) {
    super.didUpdateWidget(old);
    if (setEquals(old.topics, widget.topics)) return;
    _subscription?.cancel();
    _subscription = _client?.subscribe(
      topics: widget.topics,
      bookingId: () => widget.bookingId,
      onRefresh: () async => await widget.onRefresh(),
    );
  }

  static bool setEquals(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
