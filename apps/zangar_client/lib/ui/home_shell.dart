import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import 'home_tab.dart';
import 'profile_tab.dart';
import 'requests_tab.dart';
import 'strings.dart';

/// Signed-in shell: Главная / Заявки / Профиль.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final AuthController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: [
          const HomeTab(),
          RequestsTab(active: _tab == 1),
          ProfileTab(controller: widget.controller),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(key: const Key('tab-home'), icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s['tabHome']),
          NavigationDestination(key: const Key('tab-requests'), icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment), label: s['tabRequests']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
