import 'package:material_ui/material_ui.dart';

/// Hosts a section in its own Navigator so detail screens it pushes (order,
/// dispute, support reply, onboarding...) open inside the content area and keep
/// the sidebar and top bar, as in the references, instead of covering them.
class NestedBody extends StatefulWidget {
  const NestedBody({
    super.key,
    required this.child,
    required this.navigatorKey,
  });
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<NestedBody> createState() => NestedBodyState();
}

class NestedBodyState extends State<NestedBody> {
  late final ValueNotifier<Widget> _child = ValueNotifier(widget.child);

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
    onGenerateRoute: (_) => MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<Widget>(
        valueListenable: _child,
        builder: (_, w, _) => w,
      ),
    ),
  );
}
