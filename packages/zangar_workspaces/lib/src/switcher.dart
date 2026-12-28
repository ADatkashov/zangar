import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'controller.dart';
import 'domain.dart';
import 'strings.dart';

/// The bottom sheet of the references: the user's workspaces and one button.
Future<void> showWorkspaceSwitcher(BuildContext context, WorkspaceController controller) async {
  final chosen = await showModalBottomSheet<WorkspaceDomain>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => WorkspaceSwitcherSheet(workspaces: controller.workspaces, current: controller.current.domain),
  );
  if (chosen != null) await controller.select(chosen);
}

class WorkspaceSwitcherSheet extends StatefulWidget {
  const WorkspaceSwitcherSheet({super.key, required this.workspaces, required this.current});
  final List<Workspace> workspaces;
  final WorkspaceDomain current;

  @override
  State<WorkspaceSwitcherSheet> createState() => _WorkspaceSwitcherSheetState();
}

class _WorkspaceSwitcherSheetState extends State<WorkspaceSwitcherSheet> {
  late WorkspaceDomain _picked = widget.current;

  @override
  Widget build(BuildContext context) {
    final s = WorkspaceStrings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.xs),
            Text(s.hint, style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.md),
            DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                for (final (i, w) in widget.workspaces.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: ZSpace.md, endIndent: ZSpace.md, color: z.outline),
                  _row(context, s, w),
                ],
              ]),
            ),
            const SizedBox(height: ZSpace.md),
            FilledButton(
              key: const Key('workspace-apply'),
              onPressed: () => Navigator.of(context).pop(_picked),
              child: Text(s.apply),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, WorkspaceStrings s, Workspace w) {
    final scheme = Theme.of(context).colorScheme;
    final selected = w.domain == _picked;
    return Semantics(
      selected: selected,
      button: true,
      child: ListTile(
        key: Key('workspace-${w.domain.id}'),
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.primary,
          child: Icon(w.domain == WorkspaceDomain.beauty ? Icons.content_cut : Icons.build_outlined),
        ),
        title: Text(w.name ?? s.domain(w.domain), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: w.name == null ? null : Text(s.domain(w.domain)),
        trailing: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? scheme.primary : ZangarColors.of(context).muted),
        onTap: () => setState(() => _picked = w.domain),
      ),
    );
  }
}
