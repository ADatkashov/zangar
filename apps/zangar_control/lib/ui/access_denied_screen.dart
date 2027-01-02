import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'dispute_v31.dart' show v31Scope;
import 'strings.dart';

/// Access denied (Figma 127:247663): lock, honest explanation, and working exits to Home and Settings.
/// Shown when the server answers 403 for the current operator token.
class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key, this.onHome, this.onSettings});

  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final s = Strings.of(context);
    return Material(
      color: ZV31.of(context).bg,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ZSpace.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ZV31State.noAccess(title: s['forbiddenTitle'], body: s['forbiddenBody']),
                if (onHome != null)
                  OutlinedButton.icon(
                    key: const Key('access-home'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: onHome,
                    icon: const ZV31Icon(ZV31Glyph.home, size: 20),
                    label: Text(s['accessHome'], textAlign: TextAlign.center),
                  ),
                if (onSettings != null) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    key: const Key('access-settings'),
                    onPressed: onSettings,
                    child: Text(s['tabSettings'], textAlign: TextAlign.center),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
