import 'package:flutter/widgets.dart';

import '../booking/repository.dart' show NotConnectedBackend;
import 'threads_api.dart';

/// The dispute/support thread backend (Home Services API 1.27.0). Defaults to the honest
/// "not connected" backend when the app was built without one.
class ThreadsScope extends InheritedWidget {
  const ThreadsScope({
    super.key,
    this.api = const NotConnectedBackend(),
    required super.child,
  });

  final ThreadsApi api;

  static ThreadsScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThreadsScope>()!;

  @override
  bool updateShouldNotify(ThreadsScope old) => api != old.api;
}
