import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../ui/requests_tab.dart';
import '../ui/strings.dart';
import 'catalog_tab.dart';
import 'profile_tab.dart';
import 'super_home.dart';

/// Signed-in shell with global navigation: Главная / Сервисы / Заказы / Профиль.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final AuthController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: [
          SuperHome(active: _tab == 0, onOpenOrders: () => _go(2)),
          const CatalogTab(),
          RequestsTab(active: _tab == 2),
          ProfileTab(controller: widget.controller),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _go,
        destinations: [
          NavigationDestination(key: const Key('tab-home'), icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s['tabHome']),
          NavigationDestination(key: const Key('tab-catalog'), icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view), label: s['tabCatalog']),
          NavigationDestination(key: const Key('tab-requests'), icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: s['tabRequests']),
          NavigationDestination(key: const Key('tab-profile'), icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tabProfile']),
        ],
      ),
    );
  }
}
