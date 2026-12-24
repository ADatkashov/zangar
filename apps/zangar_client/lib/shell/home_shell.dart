import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_guard.dart';
import '../booking/scope.dart';
import '../catalog/catalog_repository.dart';
import '../checkout/scope.dart' show HomeNavigation;
import '../orders/orders_screen.dart';
import '../service_details/service_details_screen.dart';
import '../ui/strings.dart';
import 'catalog_tab.dart';
import 'profile_tab.dart';
import 'scope.dart';
import 'super_home.dart';

/// Signed-in shell with global navigation.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final AuthController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    HomeNavigation.goHome.addListener(_toHome);
  }

  @override
  void dispose() {
    HomeNavigation.goHome.removeListener(_toHome);
    super.dispose();
  }

  /// "На главную" from the order-placed screen.
  void _toHome() {
    if (mounted) _go(0);
  }

  bool _catalogOpened = false;
  int _beforeCatalog = 0;
  CatalogRequest? _request;

  /// The one catalog: a category tile or the search bar on Home opens it with that category or the focused search field.
  void _openCatalog({String? category, bool focusSearch = false}) {
    // Every entry from Home is explicit and starts from what Home asked for ("Все" resets to the category list);
    // switching to the tab with the bottom bar keeps the tab's own state.
    setState(() => _request = CatalogRequest(category: category, focusSearch: focusSearch));
    _go(1);
  }

  void _go(int i) {
    if (i == 2 && !AuthGuard.isSignedIn(context)) {
      // Guest Mode: My Orders is personal — ask at the moment of need and resume into the tab after sign-in.
      AuthGuard.require(context, reasonKey: 'authGuardOrders', action: () => _go(2));
      return;
    }
    if (_tab == i) return;
    // The photo link is short-lived: refresh it whenever the profile is opened.
    if (i == 3) ShellScope.of(context).profile.reloadDetails();
    if (_tab == 1) FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (i == 1) {
        _beforeCatalog = _tab;
        _catalogOpened = true;
      }
      _tab = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final home = ShellScope.of(context).home;
    final api = BookingScope.of(context).api;
    return PopScope(
      // Android Back / iOS swipe: only Home is the root where the OS may close the app; the Catalog returns to the tab it
      // was opened from, Orders and Profile return to Home. (Pushed routes above the shell are popped by the Navigator first.)
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _go(_tab == 1 ? _beforeCatalog : 0);
      },
      child: Scaffold(
        backgroundColor: ZHomeColors.of(context).page,
        // Each tab owns its top inset (the profile wash runs under the status bar); the nav bar owns the bottom one.
        body: IndexedStack(
          index: _tab,
          children: [
            SafeArea(
              bottom: false,
              child: SuperHome(
                active: _tab == 0,
                onOpenOrders: () => _go(2),
                onOpenCatalog: _openCatalog,
              ),
            ),
            if (_catalogOpened)
              SafeArea(
                bottom: false,
                child: ListenableBuilder(
                  listenable: home,
                  builder: (context, _) => CatalogTab(
                    repository: api is CatalogRepository ? api as CatalogRepository : null,
                    city: home.data?.city.slug,
                    onBack: () => _go(_beforeCatalog),
                    home: home,
                    request: _request,
                    onOpenService: (id, city) => openServiceDetails(context, id, city: city),
                  ),
                ),
              )
            else
              const SizedBox.shrink(),
            SafeArea(bottom: false, child: OrdersScreen(active: _tab == 2, onChoose: () => _openCatalog())),
            ProfileTab(controller: widget.controller, onOpenOrders: () => _go(2)),
          ],
        ),
        bottomNavigationBar: ZHomeNavBar(
          wrapLabels: _tab == 1,
          index: _tab,
          onSelected: _go,
          items: [
            ZHomeNavItem(
              key: const Key('tab-home'),
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: s['tabHome'],
            ),
            ZHomeNavItem(
              key: const Key('tab-catalog'),
              icon: Icons.grid_view_outlined,
              activeIcon: Icons.grid_view_rounded,
              label: s['tabCatalog'],
            ),
            ZHomeNavItem(
              key: const Key('tab-requests'),
              icon: Icons.calendar_today_outlined,
              activeIcon: Icons.calendar_today_rounded,
              label: s['tabRequests'],
            ),
            ZHomeNavItem(
              key: const Key('tab-profile'),
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: s['tabProfile'],
            ),
          ],
        ),
      ),
    );
  }
}
