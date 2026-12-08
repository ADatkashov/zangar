import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../services/services_api.dart';
import '../shell/app_settings.dart';
import '../shell/profile_screen.dart';
import 'queue_screen.dart';
import 'services_screen.dart';
import 'strings.dart';
import 'team_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api, required this.services, required this.onSignOut, this.settings});
  final OrdersApi api;
  final ServicesApi services;
  final VoidCallback onSignOut;

  /// Theme/language owned by the app; in-memory when absent (tests).
  final AppSettings? settings;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  late final AppSettings _settings = widget.settings ?? AppSettings();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      // Only the selected tab is built: every switch reloads from the server, so the queue and the team never show stale data.
      body: switch (_tab) {
        0 => QueueScreen(key: const Key('tab-body-queue'), api: widget.api),
        1 => ServicesScreen(key: const Key('tab-body-services'), api: widget.services),
        2 => TeamScreen(key: const Key('tab-body-team'), api: widget.api),
        3 => NotificationsView(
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
        _ => ProfileScreen(settings: _settings, onSignOut: widget.onSignOut),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-queue'), icon: const Icon(Icons.inbox_outlined), label: s['queue']),
          NavigationDestination(key: const Key('tab-services'), icon: const Icon(Icons.home_repair_service_outlined), selectedIcon: const Icon(Icons.home_repair_service), label: s['svcTitle']),
          NavigationDestination(key: const Key('tab-team'), icon: const Icon(Icons.groups_outlined), label: s['team']),
          NavigationDestination(key: const Key('tab-notifications'), icon: const Icon(Icons.notifications_none), selectedIcon: const Icon(Icons.notifications), label: s['tabNotifications']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
