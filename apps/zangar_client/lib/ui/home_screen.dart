import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../config.dart';
import 'strings.dart';

/// Minimal screen after sign-in. Shows no tokens and no personal data.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final theme = Theme.of(context);
    final t = c.lastRefreshOk;
    final hh = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      appBar: AppBar(title: const Text('ZANGAR')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s['signedInTitle'], key: const Key('signed-in'), style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(s['signedInBody']),
            const SizedBox(height: 24),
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
            const Spacer(),
            Text('${s['env']}: ${AppConfig.environmentLabel}', style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
