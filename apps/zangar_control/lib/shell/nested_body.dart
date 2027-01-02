import 'package:material_ui/material_ui.dart';

/// Hosts a section in its own Navigator so detail screens it pushes (order,
/// dispute, support reply, onboarding...) open inside the content area and keep
/// the sidebar and top bar, as in the references, instead of covering them.
class NestedBody extends StatefulWidget {
  const NestedBody({
    super.key,
    required this.child,
    required this.navigatorKey,
    this.detail,
  });
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  /// Set while a page lies over the section, so the phone shell can give it the place of the section's bar.
  final ValueNotifier<bool>? detail;

  @override
  State<NestedBody> createState() => NestedBodyState();
}

class NestedBodyState extends State<NestedBody> {
  late final ValueNotifier<Widget> _child = ValueNotifier(widget.child);

  late final _PageObserver _pages = _PageObserver((open) {
    final detail = widget.detail;
    if (detail == null) return;
    // Routes change while the navigator builds, so the shell is told after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) detail.value = open;
    });
  });

  @override
  void didUpdateWidget(NestedBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    _child.value = widget.child;
  }

  @override
  void dispose() {
    _child.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: widget.navigatorKey,
    observers: [_pages],
    onGenerateRoute: (_) => MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<Widget>(
        valueListenable: _child,
        builder: (_, w, _) => w,
      ),
    ),
  );
}

/// Counts the pages of a section's navigator; dialogs, sheets and menus are not pages.
class _PageObserver extends NavigatorObserver {
  _PageObserver(this.onChanged);
  final ValueChanged<bool> onChanged;
  int _count = 0;

  void _add(Route<dynamic>? route, int by) {
    if (route is! PageRoute) return;
    _count += by;
    onChanged(_count > 1);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route, 1);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route, -1);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route, -1);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _add(newRoute, 1);
    _add(oldRoute, -1);
  }
}
