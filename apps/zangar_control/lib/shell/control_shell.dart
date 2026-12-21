import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../applications/applications_api.dart';
import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../account/account_security_api.dart';
import '../marketing/banners_api.dart';
import '../reviews/reviews_api.dart';
import '../support/support_api.dart';
import '../ui/blocked_screen.dart';
import '../ui/analytics_screen.dart';
import '../ui/geography_screen.dart';
import '../ui/marketing_screen.dart';
import '../ui/business_screen.dart';
import '../ui/finance_screen.dart';
import '../ui/catalog_screen.dart';
import '../ui/clients_screen.dart';
import '../ui/orders_screen.dart';
import '../ui/reviews_screen.dart';
import '../ui/queue_screen.dart';
import '../ui/specialists_screen.dart';
import '../ui/strings.dart';
import '../ui/support_queue_screen.dart';
import 'app_settings.dart';
import 'overview_screen.dart';
import 'profile_screen.dart';

/// Canonical Control sections, in the reference sidebar order
/// (docs/control/CONTROL_IMPLEMENTATION_MATRIX.md §2). Sections without a backend
/// contract yet render an honest blocked state instead of fake data.
/// Sections whose screen draws its own page heading.
const _ownHeading = {
  _Section.clients,
  _Section.business,
  _Section.specialists,
  _Section.catalog,
  _Section.finance,
  _Section.disputesSupport,
  _Section.reviews,
  _Section.marketing,
  _Section.analytics,
  _Section.geography,
  _Section.settings,
};

enum _Section {
  overview,
  clients,
  business,
  specialists,
  orders,
  catalog,
  finance,
  disputesSupport,
  reviews,
  marketing,
  analytics,
  geography,
  admins,
  settings,
}

class _Dest {
  const _Dest(
    this.section,
    this.key,
    this.labelKey,
    this.icon,
    this.selectedIcon,
  );
  final _Section section;
  final String key;
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;
}

const _allDestinations = <_Dest>[
  _Dest(
    _Section.overview,
    'tab-overview',
    'tabOverview',
    Icons.home_outlined,
    Icons.home,
  ),
  _Dest(
    _Section.clients,
    'tab-clients',
    'tabClients',
    Icons.people_outline,
    Icons.people,
  ),
  _Dest(
    _Section.business,
    'tab-business',
    'tabBusiness',
    Icons.business_outlined,
    Icons.business,
  ),
  _Dest(
    _Section.specialists,
    'tab-specialists',
    'tabSpecialists',
    Icons.badge_outlined,
    Icons.badge,
  ),
  _Dest(
    _Section.orders,
    'tab-orders',
    'tabOrders',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
  ),
  _Dest(
    _Section.catalog,
    'tab-catalog',
    'tabCatalog',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
  ),
  _Dest(
    _Section.finance,
    'tab-finance',
    'tabFinance',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
  ),
  _Dest(
    _Section.disputesSupport,
    'tab-disputes-support',
    'tabDisputesSupport',
    Icons.support_agent_outlined,
    Icons.support_agent,
  ),
  _Dest(
    _Section.reviews,
    'tab-reviews',
    'tabReviews',
    Icons.star_outline,
    Icons.star,
  ),
  _Dest(
    _Section.marketing,
    'tab-marketing',
    'tabMarketing',
    Icons.campaign_outlined,
    Icons.campaign,
  ),
  _Dest(
    _Section.analytics,
    'tab-analytics',
    'tabAnalytics',
    Icons.analytics_outlined,
    Icons.analytics,
  ),
  _Dest(
    _Section.geography,
    'tab-geography',
    'tabGeography',
    Icons.place_outlined,
    Icons.place,
  ),
  _Dest(
    _Section.admins,
    'tab-admins',
    'tabAdmins',
    Icons.admin_panel_settings_outlined,
    Icons.admin_panel_settings,
  ),
  _Dest(
    _Section.settings,
    'tab-settings',
    'tabSettings',
    Icons.settings_outlined,
    Icons.settings,
  ),
];

const _primaryMobile = <_Section>[
  _Section.overview,
  _Section.business,
  _Section.orders,
  _Section.disputesSupport,
];

/// Deep-violet sidebar measured from the canonical references (#402577 family),
/// primary accent #7939E4. Kept app-local: shared-package tokens stay untouched.
const _sidebarTop = Color(0xFF412778);
const _sidebarBottom = Color(0xFF3A1660);
const _accent = Color(0xFF7939E4);

class ControlShell extends StatefulWidget {
  const ControlShell({
    super.key,
    required this.api,
    required this.partners,
    required this.support,
    this.orders,
    this.catalog,
    this.applications,
    this.reviews,
    this.banners,
    this.accountSecurity,
    required this.settings,
    required this.onSignOut,
  });
  final DisputesApi api;
  final PartnersApi partners;
  final SupportApi support;

  /// Order list and history; the section is shown only when the app provides it.
  final ControlOrdersApi? orders;

  /// Services, categories and clients; shown inside the directory when the app provides it.
  final CatalogApi? catalog;
  final ApplicationsApi? applications;

  /// Reviews moderation queue; the section shows an honest blocked state when absent.
  final ReviewsApi? reviews;

  /// Home banners; the marketing section shows an honest blocked state when absent.
  final BannersApi? banners;

  /// Own-account sessions/credentials in settings; the card is skipped when absent.
  final AccountSecurityApi? accountSecurity;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ControlShell> createState() => _ControlShellState();
}

class _ControlShellState extends State<ControlShell> {
  final GlobalKey<ScaffoldState> _compactScaffoldKey =
      GlobalKey<ScaffoldState>();

  /// Navigator of the wide layout's content area; null in the compact layout, where details go on the root Navigator.
  final Map<_Section, GlobalKey<NavigatorState>> _nestedKeys = {};
  GlobalKey<NavigatorState> _nestedKey(_Section section) =>
      _nestedKeys.putIfAbsent(section, GlobalKey<NavigatorState>.new);
  _Section _section = _Section.overview;
  bool _collapsed = false;
  int _disputesSegment = 0; // 0 = disputes, 1 = support

  void _select(_Section section) => setState(() => _section = section);

  /// Central system/gesture Back policy. Order: open drawer, then the section's own pushed screens (honouring their
  /// unsaved-changes guards), then any other section returns to Home, and only Home leaves the app. Dialogs and sheets
  /// sit above this route and are dismissed by the framework before this runs.
  Future<void> _onBack(bool didPop, Object? result) async {
    if (didPop) return;
    final scaffold = _compactScaffoldKey.currentState;
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }
    final nested = _nestedKey(_section).currentState;
    if (nested != null && await nested.maybePop()) return;
    if (!mounted) return;
    if (_section != _Section.overview) {
      _select(_Section.overview);
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await SystemNavigator.pop();
    }
  }

  void _openDisputesSupport(int segment) => setState(() {
    _section = _Section.disputesSupport;
    _disputesSegment = segment;
  });

  List<_Dest> get _destinations => [
    for (final d in _allDestinations)
      if (switch (d.section) {
        _Section.orders => widget.orders != null,
        _Section.clients || _Section.catalog => widget.catalog != null,
        _ => true,
      })
        d,
  ];

  String _label(Strings s, _Section section) =>
      s[_allDestinations.firstWhere((d) => d.section == section).labelKey];

  Widget _blocked(
    Strings s,
    _Section section,
    IconData icon,
    String bodyKey,
  ) => BlockedScreen(
    icon: icon,
    title: s[_allDestinations.firstWhere((d) => d.section == section).labelKey],
    body: s[bodyKey],
  );

  Widget _body(Strings s) => switch (_section) {
    _Section.overview => OverviewScreen(
      disputes: widget.api,
      support: widget.support,
      orders: widget.orders,
      partners: widget.partners,
      catalog: widget.catalog,
      onDisputes: () => _openDisputesSupport(0),
      onSupport: () => _openDisputesSupport(1),
      onOrders: () => _select(_Section.orders),
    ),
    _Section.clients => ClientsScreen(
      key: const Key('section-clients'),
      api: widget.catalog!,
      onGoHome: () => _select(_Section.overview),
      onGoSettings: () => _select(_Section.settings),
    ),
    _Section.business => BusinessScreen(
      key: const Key('section-business'),
      orders: widget.orders,
      partners: widget.partners,
      applications: widget.applications,
      onGoHome: () => _select(_Section.overview),
      onGoSettings: () => _select(_Section.settings),
    ),
    _Section.specialists => SpecialistsScreen(
      key: const Key('section-specialists'),
      api: widget.partners,
      orders: widget.orders,
      onGoHome: () => _select(_Section.overview),
      onGoSettings: () => _select(_Section.settings),
    ),
    _Section.orders => OrdersScreen(
      key: const Key('section-orders'),
      api: widget.orders!,
    ),
    _Section.catalog => CatalogScreen(
      key: const Key('section-catalog'),
      catalog: widget.catalog!,
    ),
    _Section.finance =>
      widget.orders != null
          ? FinanceScreen(
              key: const Key('section-finance'),
              api: widget.orders!,
              onGoHome: () => _select(_Section.overview),
              onGoSettings: () => _select(_Section.settings),
            )
          : _blocked(
              s,
              _Section.finance,
              Icons.account_balance_wallet_outlined,
              'blockedFinance',
            ),
    _Section.disputesSupport => Column(
      key: const Key('section-disputes-support'),
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.xs,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.xs),
                  child: ChoiceChip(
                    key: const Key('seg-disputes'),
                    label: Text(s['tabQueue']),
                    selected: _disputesSegment == 0,
                    onSelected: (_) => setState(() => _disputesSegment = 0),
                  ),
                ),
                ChoiceChip(
                  key: const Key('seg-support'),
                  label: Text(s['tabSupport']),
                  selected: _disputesSegment == 1,
                  onSelected: (_) => setState(() => _disputesSegment = 1),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _disputesSegment == 0
              ? QueueScreen(
                  key: const Key('tab-body-queue'),
                  api: widget.api,
                  onGoHome: () => _select(_Section.overview),
                  onGoSettings: () => _select(_Section.settings),
                )
              : SupportQueueScreen(
                  key: const Key('tab-body-support'),
                  api: widget.support,
                  onGoHome: () => _select(_Section.overview),
                  onGoSettings: () => _select(_Section.settings),
                ),
        ),
      ],
    ),
    _Section.reviews =>
      widget.reviews == null
          ? _blocked(s, _Section.reviews, Icons.star_outline, 'blockedReviews')
          : ReviewsScreen(
              key: const Key('section-reviews'),
              api: widget.reviews!,
              onGoHome: () => _select(_Section.overview),
              onGoSettings: () => _select(_Section.settings),
            ),
    _Section.marketing =>
      widget.banners != null
          ? MarketingScreen(
              key: const Key('section-marketing'),
              api: widget.banners!,
              onGoHome: () => _select(_Section.overview),
              onGoSettings: () => _select(_Section.settings),
            )
          : _blocked(
              s,
              _Section.marketing,
              Icons.campaign_outlined,
              'blockedMarketing',
            ),
    _Section.analytics =>
      widget.orders != null
          ? AnalyticsScreen(
              key: const Key('section-analytics'),
              api: widget.orders!,
              catalog: widget.catalog,
              partners: widget.partners,
              onGoHome: () => _select(_Section.overview),
              onGoSettings: () => _select(_Section.settings),
            )
          : _blocked(
              s,
              _Section.analytics,
              Icons.analytics_outlined,
              'blockedAnalytics',
            ),
    _Section.geography =>
      widget.catalog != null
          ? GeographyScreen(
              key: const Key('section-geography'),
              api: widget.catalog!,
              onGoHome: () => _select(_Section.overview),
              onGoSettings: () => _select(_Section.settings),
            )
          : _blocked(
              s,
              _Section.geography,
              Icons.place_outlined,
              'blockedGeography',
            ),
    _Section.admins => _blocked(
      s,
      _Section.admins,
      Icons.admin_panel_settings_outlined,
      'blockedAdmins',
    ),
    _Section.settings => ProfileScreen(
      settings: widget.settings,
      onSignOut: widget.onSignOut,
      catalog: widget.catalog,
      orders: widget.orders,
      accountSecurity: widget.accountSecurity,
    ),
  };

  Widget _sidebar(
    Strings s, {
    required bool collapsed,
    VoidCallback? onToggleCollapse,
    bool popOnSelect = false,
  }) {
    final destinations = _destinations;
    return Container(
      key: const Key('control-sidebar'),
      width: collapsed ? 76 : 252,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_sidebarTop, _sidebarBottom],
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? 14 : 18,
                18,
                collapsed ? 14 : 18,
                20,
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: CustomPaint(
                      painter: ZangarMarkPainter(Colors.white),
                      size: const Size(38, 38),
                    ),
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ZANGAR',
                            maxLines: 1,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                          ),
                          Text(
                            'Control',
                            maxLines: 1,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12),
                children: [
                  for (final d in destinations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: InkWell(
                        key: Key(d.key),
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          _select(d.section);
                          if (popOnSelect) Navigator.of(context).pop();
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: collapsed ? 10 : 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: _section == d.section
                                ? _accent
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _section == d.section ? d.selectedIcon : d.icon,
                                size: 21,
                                color: _section == d.section
                                    ? Colors.white
                                    : Colors.white70,
                              ),
                              if (!collapsed) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    s[d.labelKey],
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: _section == d.section
                                              ? Colors.white
                                              : Colors.white70,
                                          fontWeight: _section == d.section
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (onToggleCollapse != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: InkWell(
                  key: const Key('sidebar-collapse'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: onToggleCollapse,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          collapsed
                              ? Icons.keyboard_double_arrow_right
                              : Icons.keyboard_double_arrow_left,
                          size: 20,
                          color: Colors.white70,
                        ),
                        if (!collapsed) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s['navCollapse'],
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.white70),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(Strings s, {required bool showAdminChip}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _label(s, _section),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Screens that draw their own page heading get the section as
              // a quiet breadcrumb (as in the references) instead of a second
              // big title.
              style: _ownHeading.contains(_section)
                  ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: ZangarColors.of(context).muted,
                    )
                  : Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            key: const Key('theme-toggle'),
            tooltip: isDark ? 'Light' : 'Dark',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () => widget.settings.setTheme(
              isDark ? ThemeMode.light : ThemeMode.dark,
            ),
          ),
          if (showAdminChip)
            InkWell(
              key: const Key('admin-chip'),
              borderRadius: BorderRadius.circular(24),
              onTap: () => _select(_Section.settings),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: _accent,
                      child: const Text(
                        'A',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      s['adminTitle'],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: _onBack,
    child: _layout(context),
  );

  Widget _layout(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 960 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                _sidebar(
                  s,
                  collapsed: _collapsed,
                  onToggleCollapse: () =>
                      setState(() => _collapsed = !_collapsed),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      _header(s, showAdminChip: true),
                      Expanded(
                        child: _NestedBody(
                          key: ValueKey(_section),
                          navigatorKey: _nestedKey(_section),
                          child: _body(s),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final primary = [
          for (final section in _primaryMobile)
            if (_destinations.any((d) => d.section == section))
              _destinations.firstWhere((d) => d.section == section),
        ];
        final primaryIndex = primary.indexWhere((d) => d.section == _section);
        return Scaffold(
          key: _compactScaffoldKey,
          appBar: AppBar(
            title: Text(_label(s, _section)),
            actions: [
              IconButton(
                key: const Key('theme-toggle-compact'),
                icon: Icon(
                  Theme.of(context).brightness == Brightness.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                onPressed: () => widget.settings.setTheme(
                  Theme.of(context).brightness == Brightness.dark
                      ? ThemeMode.light
                      : ThemeMode.dark,
                ),
              ),
            ],
          ),
          drawer: Drawer(
            child: _sidebar(s, collapsed: false, popOnSelect: true),
          ),
          body: _body(s),
          bottomNavigationBar: NavigationBar(
            selectedIndex: primaryIndex >= 0 ? primaryIndex : primary.length,
            onDestinationSelected: (index) {
              if (index < primary.length) {
                _select(primary[index].section);
              } else {
                _compactScaffoldKey.currentState?.openDrawer();
              }
            },
            destinations: [
              for (final d in primary)
                NavigationDestination(
                  key: Key(d.key),
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: s[d.labelKey],
                ),
              NavigationDestination(
                key: const Key('tab-more'),
                icon: const Icon(Icons.menu),
                selectedIcon: const Icon(Icons.menu),
                label: s['tabMore'],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Hosts a section in its own Navigator so detail screens it pushes (order,
/// dispute, support reply, onboarding...) open inside the content area and keep
/// the sidebar and top bar, as in the references, instead of covering them.
class _NestedBody extends StatefulWidget {
  const _NestedBody({
    super.key,
    required this.child,
    required this.navigatorKey,
  });
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<_NestedBody> createState() => _NestedBodyState();
}

class _NestedBodyState extends State<_NestedBody> {
  late final ValueNotifier<Widget> _child = ValueNotifier(widget.child);

  @override
  void didUpdateWidget(_NestedBody old) {
    super.didUpdateWidget(old);
    _child.value = widget.child;
  }

  @override
  void dispose() {
    _child.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: widget.navigatorKey,
    onGenerateRoute: (_) => MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<Widget>(
        valueListenable: _child,
        builder: (_, w, _) => w,
      ),
    ),
  );
}
