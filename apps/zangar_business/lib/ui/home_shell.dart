import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import '../shell/app_settings.dart';
import '../shell/profile_screen.dart';
import 'queue_screen.dart';
import 'strings.dart';
import 'team_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api, required this.onSignOut, this.settings});
  final OrdersApi api;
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
        1 => TeamScreen(key: const Key('tab-body-team'), api: widget.api),
        _ => ProfileScreen(settings: _settings, onSignOut: widget.onSignOut),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-queue'), icon: const Icon(Icons.inbox_outlined), label: s['queue']),
          NavigationDestination(key: const Key('tab-team'), icon: const Icon(Icons.groups_outlined), label: s['team']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
