import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Dedicated access-denied state (matrix slot 005, refs CTRL-002 / ref-055):
/// drawn lock illustration, honest explanation, and working exits to Home/Settings.
/// Shown when the server answers 403 for the current operator token.
class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key, this.onHome, this.onSettings});

  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: ZCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.lg, horizontal: ZSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 120,
                    height: 96,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                      ),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.lock, size: 52, color: Colors.white),
                        Positioned(
                          right: 14,
                          bottom: 12,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: const Icon(Icons.block, size: 18, color: Color(0xFF6D28D9)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  Text(s['forbiddenTitle'], style: t.headlineSmall, textAlign: TextAlign.center),
                  const SizedBox(height: ZSpace.sm),
                  Text(
                    s['forbiddenBody'],
                    style: t.bodyMedium?.copyWith(color: colors.muted),
                    textAlign: TextAlign.center,
                  ),
                  if (onHome != null || onSettings != null) ...[
                    const SizedBox(height: ZSpace.lg),
                    if (onHome != null)
                      FilledButton.icon(
                        key: const Key('access-home'),
                        onPressed: onHome,
                        icon: const Icon(Icons.home_outlined),
                        label: Text(s['accessHome']),
                      ),
                    if (onSettings != null)
                      TextButton(
                        key: const Key('access-settings'),
                        onPressed: onSettings,
                        child: Text(s['tabSettings']),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
