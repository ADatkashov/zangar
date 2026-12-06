import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../config.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'addresses_screen.dart';
import 'scope.dart';
import 'settings_screen.dart';
import 'support_screen.dart';

/// Account hub: addresses, settings, support, sign-out. Shows no tokens and no personal data.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.controller});
  final AuthController controller;

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final t = c.lastRefreshOk;
    final hh = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['profile'], style: theme.textTheme.headlineSmall),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(children: [
              CircleAvatar(radius: 26, backgroundColor: z.primaryContainer, child: Icon(Icons.person, color: z.onPrimaryContainer)),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['signedInTitle'], key: const Key('signed-in'), style: theme.textTheme.titleLarge),
                  Text(s['signedInBody'], style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          _MenuTile(key: const Key('menu-addresses'), icon: Icons.location_on_outlined, label: s['addresses'], onTap: () => _push(context, const AddressesScreen())),
          _MenuTile(key: const Key('menu-settings'), icon: Icons.settings_outlined, label: s['settings'], onTap: () => _push(context, SettingsScreen(controller: c))),
          _MenuTile(key: const Key('menu-support'), icon: Icons.support_agent_outlined, label: s['support'], onTap: () => _push(context, const SupportScreen())),
          const SizedBox(height: ZSpace.lg),
          if (t != null) Text('${s['refreshedAt']} $hh', key: const Key('refreshed')),
          if (c.refreshFailed) Text(s['refreshFailed'], key: const Key('refresh-failed')),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('refresh'),
            onPressed: c.refreshing ? null : c.refreshNow,
            child: Text(c.refreshing ? s['refreshing'] : s['refresh']),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('logout'),
            onPressed: () async {
              final addresses = ShellScope.of(context).addresses;
              await addresses.clear(); // the next person on a shared phone must not see these
              await c.logout();
            },
            child: Text(s['logout']),
          ),
          const SizedBox(height: ZSpace.lg),
          Text('${s['env']}: ${AppConfig.environmentLabel}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({super.key, required this.icon, required this.label, required this.onTap});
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
