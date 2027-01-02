import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

/// Opens the workspace switcher; nothing at all for a person with a single domain.
class WorkspaceSwitchButton extends StatelessWidget {
  const WorkspaceSwitchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = WorkspaceScope.switchable(context);
    if (controller == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: OutlinedButton.icon(
        key: const Key('switch-workspace'),
        onPressed: () => showWorkspaceSwitcher(context, controller),
        icon: const Icon(Icons.swap_horiz),
        label: Text(WorkspaceStrings.of(context).title),
      ),
    );
  }
}
