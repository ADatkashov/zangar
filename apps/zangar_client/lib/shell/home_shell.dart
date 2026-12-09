import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
    final home = ZHomeColors.of(context);
    final homeOverlay = Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    return Scaffold(
      // Only the Home tab uses the Home design's page colour; the other tabs keep the shared theme background.
      backgroundColor: _tab == 0 ? home.page : null,
      appBar: _tab == 0
          ? AppBar(
              toolbarHeight: 0,
              elevation: 0,
              backgroundColor: home.page,
              systemOverlayStyle: homeOverlay.copyWith(statusBarColor: home.page, systemStatusBarContrastEnforced: false),
            )
          : null,
      body: SafeArea(
        child: IndexedStack(index: _tab, children: [
          SuperHome(active: _tab == 0, onOpenOrders: () => _go(2)),
          const CatalogTab(),
          RequestsTab(active: _tab == 2),
          ProfileTab(controller: widget.controller),
        ]),
      ),
      bottomNavigationBar: ZHomeNavBar(
        index: _tab,
        onSelected: _go,
        items: [
          ZHomeNavItem(key: const Key('tab-home'), icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: s['tabHome']),
          ZHomeNavItem(key: const Key('tab-catalog'), icon: Icons.grid_view_outlined, activeIcon: Icons.grid_view_rounded, label: s['tabCatalog']),
          ZHomeNavItem(key: const Key('tab-requests'), icon: Icons.calendar_today_outlined, activeIcon: Icons.calendar_today_rounded, label: s['tabRequests']),
          ZHomeNavItem(key: const Key('tab-profile'), icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: s['tabProfile']),
        ],
      ),
    );
  }
}
