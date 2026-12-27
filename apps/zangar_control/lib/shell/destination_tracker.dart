import 'package:material_ui/material_ui.dart';

/// Remembers which destination routes (named `dest:...`, see `DestinationRouter.keyOf`) are open on a Navigator, so a
/// repeated push/link for the same order, dispute or application never stacks a second copy: the existing screen is
/// brought back to the top instead (screens above it are popped through `maybePop`, honouring unsaved-changes guards).
class DestinationTracker extends NavigatorObserver {
  final List<String> _open = [];

  bool isOpen(String key) => _open.contains(key);

  bool _tracked(Route<dynamic> r) => r.settings.name?.startsWith('dest:') ?? false;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_tracked(route)) _open.add(route.settings.name!);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _drop(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _drop(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _drop(oldRoute);
    if (newRoute != null && _tracked(newRoute)) _open.add(newRoute.settings.name!);
  }

  void _drop(Route<dynamic> route) {
    if (_tracked(route)) _open.remove(route.settings.name);
  }

  static Route<dynamic>? _top(NavigatorState nav) {
    Route<dynamic>? top;
    nav.popUntil((r) {
      top = r;
      return true;
    });
    return top;
  }

  /// If [key] is already open, makes it the topmost screen and returns true (the caller then must not push again).
  /// Stops early when a screen above refuses to close (unsaved changes pending): the operator decides, nothing is lost.
  Future<bool> reveal(NavigatorState nav, String key) async {
    if (!isOpen(key)) return false;
    for (var i = 0; i < 32 && _top(nav)?.settings.name != key; i++) {
      final before = _top(nav);
      await nav.maybePop();
      if (before == null || before.isActive) break; // refused to close: a guard is asking the operator
    }
    return true;
  }
}
