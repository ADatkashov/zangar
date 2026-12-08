import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/jobs_screen.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_screen.dart';

/// Signed-in shell: Активные / История / Профиль. Only the selected tab is built, so every switch reloads from the server
/// (a job finished in "Активные" must show up in "История" without a manual refresh).
class ProShell extends StatefulWidget {
  const ProShell({super.key, required this.api, required this.settings, required this.onSignOut});
  final JobsApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ProShell> createState() => _ProShellState();
}

class _ProShellState extends State<ProShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final body = switch (_tab) {
      0 => JobsScreen(key: const Key('tab-body-active'), api: widget.api, history: false),
      1 => JobsScreen(key: const Key('tab-body-history'), api: widget.api, history: true),
      2 => NotificationsView(
          key: const Key('tab-body-notifications'),
          load: widget.api.notifications,
          markRead: widget.api.markNotificationsRead,
          title: s['notificationsTitle'],
          describe: (n) => describeFeedItem(n, (k) => s[k]),
          formatWhen: (t) => formatWhen(s.lang, t),
          emptyTitle: s['notificationsEmptyTitle'],
          emptyBody: s['notificationsEmptyBody'],
          failedText: s['notificationsFailed'],
          retryLabel: s['retry'],
        ),
      _ => ProfileScreen(settings: widget.settings, onSignOut: widget.onSignOut),
    };
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-active'), icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment), label: s['tabActive']),
          NavigationDestination(key: const Key('tab-history'), icon: const Icon(Icons.history), selectedIcon: const Icon(Icons.history), label: s['tabHistory']),
          NavigationDestination(key: const Key('tab-notifications'), icon: const Icon(Icons.notifications_none), selectedIcon: const Icon(Icons.notifications), label: s['tabNotifications']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
