import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../config.dart';
import 'strings.dart';
import 'theme.dart';

/// Session information and sign-out. Shows no tokens and no personal data.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.controller});
  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final theme = Theme.of(context);
    final t = c.lastRefreshOk;
    final hh = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['profile'], style: theme.textTheme.headlineSmall),
          const SizedBox(height: ZSpace.md),
          Text(s['signedInTitle'], key: const Key('signed-in'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(s['signedInBody']),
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
          FilledButton(key: const Key('logout'), onPressed: c.logout, child: Text(s['logout'])),
          const SizedBox(height: ZSpace.xl),
          Text('${s['env']}: ${AppConfig.environmentLabel}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
