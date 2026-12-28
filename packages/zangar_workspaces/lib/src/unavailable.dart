import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

class WorkspaceUnavailable extends StatelessWidget {
  const WorkspaceUnavailable({super.key, required this.onRetry, required this.onSignOut});
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = WorkspaceStrings.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(ZSpace.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: ZSpace.md),
                Text(s.unavailable, key: const Key('workspace-unavailable'), textAlign: TextAlign.center),
                const SizedBox(height: ZSpace.md),
                FilledButton(key: const Key('workspace-retry'), onPressed: onRetry, child: Text(s.retry)),
                TextButton(key: const Key('workspace-sign-out'), onPressed: onSignOut, child: Text(s.signOut)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
