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
  /// A navigator moves to a new state when the shell changes layout around it; its observer and the root page's child
  /// move with it, or the shell would lose count of the open pages and the section would stop updating.
  static final _kept = Expando<({_PageObserver pages, ValueNotifier<Widget> child})>();

  late final _own = _kept[widget.navigatorKey] ??= (pages: _PageObserver(), child: ValueNotifier(widget.child));

  @override
  void initState() {
    super.initState();
    _own.pages.onChanged = _tell;
    _show(widget.child);
    _own.pages._report();
  }

  void _tell(NestedPage open) {
    // Routes change while the navigator builds, so the shell is told after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.detail?.value = open;
    });
  }

  /// The root page may already listen, so it is not told while the tree builds.
  void _show(Widget child) {
    if (identical(_own.child.value, child)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _own.child.value = widget.child;
    });
  }

  @override
  void didUpdateWidget(NestedBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    _own.child.value = widget.child;
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: widget.navigatorKey,
    observers: [_own.pages],
    onGenerateRoute: (_) => MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<Widget>(
        valueListenable: _own.child,
        builder: (_, w, _) => w,
      ),
    ),
  );
}

/// Follows the pages of a section's navigator; dialogs, sheets and menus are not pages.
class _PageObserver extends NavigatorObserver {
  ValueChanged<NestedPage>? onChanged;
  final List<Route<dynamic>> _open = [];

  void _report() => onChanged?.call(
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
