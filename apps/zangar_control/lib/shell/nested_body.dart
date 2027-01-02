import 'package:material_ui/material_ui.dart';

/// What lies over a section: nothing, a pushed page, or a pushed page that draws the bottom tabs itself.
enum NestedPage { none, pushed, ownTabs }

/// The shell's [tabs], or nothing while the page over the section draws its own.
Widget? shellTabs(NestedPage page, Widget tabs) => page == NestedPage.ownTabs ? null : tabs;

/// Route name of a page that draws the bottom tabs itself, or has none in its frame, so the shell takes its own away.
const ownTabsRoute = 'own-tabs';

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

  /// Set while a page lies over the section, so the phone shell can give it the place of the section's bars.
  final ValueNotifier<NestedPage>? detail;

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

/// Follows the pages of a section's navigator; dialogs, sheets and menus are not pages.
class _PageObserver extends NavigatorObserver {
  _PageObserver(this.onChanged);
  final ValueChanged<NestedPage> onChanged;
  final List<Route<dynamic>> _open = [];

  void _report() => onChanged(
    _open.length < 2
        ? NestedPage.none
        : _open.last.settings.name == ownTabsRoute
        ? NestedPage.ownTabs
        : NestedPage.pushed,
  );

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _open.add(route);
    _report();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _drop(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _drop(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _open.indexOf(oldRoute);
    if (at < 0 || newRoute == null) return;
    _open[at] = newRoute;
    _report();
  }

  void _drop(Route<dynamic> route) {
    if (_open.remove(route)) _report();
  }
}
