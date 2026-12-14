import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_guard.dart';
import '../config.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'settings_screen.dart';

/// The signed-out Profile tab (Guest Mode): an invitation + the settings/support entries that make sense
/// without an account. Opening it never forces the sign-in form; the user chooses when to enter.
class GuestProfileScreen extends StatelessWidget {
  const GuestProfileScreen({super.key, required this.controller});
  final AuthController controller;

  Future<void> _login(BuildContext context) => AuthGuard.pushSignIn(context);

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    return ListView(
      key: const Key('guest-profile'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Text(s['profile'], style: theme.textTheme.headlineSmall),
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CircleAvatar(radius: 26, backgroundColor: z.primaryContainer, child: Icon(Icons.person_outline, color: z.onPrimaryContainer)),
            const SizedBox(height: ZSpace.sm),
            Text(s['guestTitle'], key: const Key('guest-title'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(s['guestBody'], style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.md),
            FilledButton(key: const Key('guest-login'), onPressed: () => _login(context), child: Text(s['guestLogin'])),
          ]),
        ),
        const SizedBox(height: ZSpace.md),
        _Tile(key: const Key('guest-settings'), icon: Icons.settings_outlined, label: s['settings'], onTap: () => _push(context, SettingsScreen(controller: controller))),
        _Tile(
          key: const Key('guest-support'),
          icon: Icons.support_agent_outlined,
          label: s['support'],
          onTap: () => AuthGuard.require(context, reasonKey: 'authGuardSupport', action: () {}),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(s['guestLegalPending'], key: const Key('guest-legal-pending'), style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
        const SizedBox(height: 12),
        if (AppConfig.environmentLabel.isNotEmpty)
          Text('${s['env']}: ${AppConfig.environmentLabel}', style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ZCard(
        onTap: onTap,
        child: Row(children: [
          Icon(icon, color: z.primary),
          const SizedBox(width: ZSpace.md),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
          Icon(Icons.chevron_right, color: z.muted),
        ]),
      ),
    );
  }
}
