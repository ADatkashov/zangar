import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Shown above the default workspace when the account is not in it and another direction could not be checked:
/// the open direction keeps working, the check can be repeated.
class WorkspaceUncheckedBanner extends StatelessWidget {
  const WorkspaceUncheckedBanner({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = WorkspaceStrings.of(context);
    final z = ZangarColors.of(context);
    return Material(
      color: z.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.xs, ZSpace.xs),
          child: Row(children: [
            const Icon(Icons.cloud_off_outlined, size: 20),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Text(s.unavailable,
                  key: const Key('workspace-unavailable'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.ink)),
            ),
            TextButton(key: const Key('workspace-retry'), onPressed: onRetry, child: Text(s.retry)),
          ]),
        ),
      ),
    );
  }
}
