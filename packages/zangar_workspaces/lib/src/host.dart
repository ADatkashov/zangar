import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'unavailable.dart';

/// Gives the screens of a workspace the controller, so they can offer the switcher.
class WorkspaceScope extends InheritedNotifier<WorkspaceController> {
  const WorkspaceScope({super.key, required WorkspaceController controller, required super.child}) : super(notifier: controller);

  /// The controller when the user may switch; null otherwise (show nothing).
  static WorkspaceController? switchable(BuildContext context) {
    final controller = context.dependOnInheritedWidgetOfExactType<WorkspaceScope>()?.notifier;
    return controller != null && controller.canSwitch ? controller : null;
  }
}

/// The signed-in home of an app: loads the memberships and builds the current module.
class WorkspaceHost extends StatefulWidget {
  const WorkspaceHost({super.key, required this.controller, required this.onSignOut, this.loading});

  final WorkspaceController controller;
  final VoidCallback onSignOut;
  final WidgetBuilder? loading;

  @override
  State<WorkspaceHost> createState() => _WorkspaceHostState();
}

class _WorkspaceHostState extends State<WorkspaceHost> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.load());
  }

  Widget _ready(BuildContext context) {
    final controller = widget.controller;
    return Column(children: [
      if (controller.unchecked) WorkspaceUncheckedBanner(onRetry: () => unawaited(controller.refresh())),
      Expanded(
        // Keyed by domain: a switch starts the other module from scratch.
        key: ValueKey(controller.current.domain),
        child: MediaQuery.removePadding(
          context: context,
          removeTop: controller.unchecked,
          child: Builder(builder: controller.current.builder),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => WorkspaceScope(
        controller: widget.controller,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => switch (widget.controller.status) {
            WorkspaceStatus.loading =>
              widget.loading?.call(context) ?? const Scaffold(body: Center(child: CircularProgressIndicator())),
            WorkspaceStatus.ready => _ready(context),
          },
        ),
      );
}
