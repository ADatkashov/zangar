import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_guard.dart';
import '../booking/http_backend.dart' show HttpBackend;
import '../booking/scope.dart';
import '../catalog/catalog_repository.dart';
import '../checkout/scope.dart' show HomeNavigation;
import '../home/home_controller.dart';
import '../orders/orders_screen.dart';
import '../service_details/service_details_screen.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/services_hub.dart';
import '../verticals/verticals_api.dart';
import '../verticals/verticals_controller.dart';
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
  VerticalsController? _verticals;
  String? _lang;

  @override
  void initState() {
    super.initState();
    HomeNavigation.goHome.addListener(_toHome);
    HomeNavigation.openCatalog.addListener(_toCategory);
    // Asked before the shell existed (splash or welcome screen).
    WidgetsBinding.instance.addPostFrameCallback((_) => _toCategory());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_verticals == null) {
      final Object api = BookingScope.of(context).api;
      _verticals = VerticalsController(api is VerticalsApi ? api : (api is HttpBackend ? HttpVerticalsApi.of(api) : null),
          openable: {Vertical.homeServices, ...VerticalScope.read(context).codes},
          changes: VerticalScope.read(context),
          isAvailable: VerticalScope.read(context).available);
      ShellScope.of(context).home.addListener(_loadVerticals);
      _home = ShellScope.of(context).home;
    }
    _lang = Strings.of(context).lang;
    _loadVerticals();
  }

  HomeController? _home;

  /// The directions depend on the city, which the Home answer names, and on the language.
  void _loadVerticals() {
    final lang = _lang;
    if (mounted && lang != null) _verticals?.load(city: _home?.citySlug, lang: lang);
  }

  @override
  void dispose() {
    _home?.removeListener(_loadVerticals);
    _verticals?.dispose();
    HomeNavigation.goHome.removeListener(_toHome);
    HomeNavigation.openCatalog.removeListener(_toCategory);
    super.dispose();
  }

  /// "На главную" from the order-placed screen.
  void _toHome() {
    if (mounted) _go(0);
  }

  void _toCategory() {
    final category = HomeNavigation.openCatalog.value;
    if (!mounted || category == null) return;
    HomeNavigation.openCatalog.value = null;
    _openCatalog(category: category);
  }

  /// The Services tab shows the hub, or the home services catalog inside it (the bottom bar stays).
  bool _catalogOpen = false;
  bool _catalogBuilt = false;

  /// Where Back from the catalog returns: the hub (null) or the tab it was opened from.
  int? _catalogFrom;
  CatalogRequest? _request;

  /// The one catalog: a category tile or the search bar on Home opens it with that category or the focused search field.
  void _openCatalog({String? category, bool focusSearch = false}) {
    // Every entry from Home is explicit and starts from what Home asked for ("Все" resets to the category list);
    // switching to the tab with the bottom bar keeps the tab's own state.
    setState(() {
      _request = CatalogRequest(category: category, focusSearch: focusSearch);
      _catalogFrom = _tab == 1 ? null : _tab;
      _catalogOpen = _catalogBuilt = true;
    });
    _go(1);
  }

  void _closeCatalog() {
    final from = _catalogFrom;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _catalogOpen = false;
      _catalogFrom = null;
    });
    if (from != null) _go(from);
  }

  /// A direction card resumes the catalog as it was left; the first time it opens on the category list.
  void _openVertical(String code) {
    if (code != Vertical.homeServices) return VerticalScope.read(context).byCode(code)?.openCatalog(context);
    if (!_catalogBuilt) return _openCatalog();
    setState(() {
      _catalogFrom = _tab == 1 ? null : _tab;
      _catalogOpen = true;
    });
    _go(1);
  }

  /// A tap on the already open Services tab returns to the hub; a switch keeps the tab as it was left.
  void _onNav(int i) {
    if (i == 1 && _tab == 1 && _catalogOpen) {
      _catalogFrom = null;
      _closeCatalog();
      return;
    }
    _go(i);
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
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final home = ShellScope.of(context).home;
    final api = BookingScope.of(context).api;
    return PopScope(
      // Android Back / iOS swipe: only Home is the root where the OS may close the app; the Catalog returns to where it was
      // opened from (the hub or a tab), the other tabs return to Home. (Pushed routes above the shell are popped by the Navigator first.)
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _tab == 1 && _catalogOpen ? _closeCatalog() : _go(0);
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
                verticals: _verticals!,
                onOpenVertical: _openVertical,
              ),
            ),
            SafeArea(
              bottom: false,
              child: IndexedStack(
                index: _catalogOpen ? 1 : 0,
                children: [
                  ServicesHub(
                    home: home,
                    verticals: _verticals!,
                    onSearch: () => _openCatalog(focusSearch: true),
                    onOpenVertical: _openVertical,
                    onOpenCategory: (id) => _openCatalog(category: id),
                  ),
                  if (_catalogBuilt)
                    ListenableBuilder(
                      listenable: home,
                      builder: (context, _) => CatalogTab(
                        repository: api is CatalogRepository ? api as CatalogRepository : null,
                        city: home.citySlug,
                        onBack: _closeCatalog,
                        home: home,
                        request: _request,
                        onOpenService: (id, city) => openServiceDetails(context, id, city: city),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              ),
            ),
            SafeArea(bottom: false, child: OrdersScreen(active: _tab == 2, onChoose: () => _openCatalog())),
            ProfileTab(controller: widget.controller, onOpenOrders: () => _go(2)),
          ],
        ),
        bottomNavigationBar: ZHomeNavBar(
          wrapLabels: _tab == 1 && _catalogOpen,
          index: _tab,
          onSelected: _onNav,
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
