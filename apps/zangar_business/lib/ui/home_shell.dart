import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart';
import 'queue_screen.dart';
import 'strings.dart';
import 'team_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api, required this.onSignOut});
  final OrdersApi api;
  final VoidCallback onSignOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        QueueScreen(api: widget.api),
        TeamScreen(api: widget.api, onSignOut: widget.onSignOut),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-queue'), icon: const Icon(Icons.inbox_outlined), label: s['queue']),
          NavigationDestination(key: const Key('tab-team'), icon: const Icon(Icons.groups_outlined), label: s['team']),
        ],
      ),
    );
  }
}
