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
import 'section_stack.dart';
import 'section_back.dart';
import '../ui/blocked_screen.dart';
import '../ui/analytics_screen.dart';
import '../ui/geography_screen.dart';
import '../ui/marketing_screen.dart';
import '../ui/business_screen.dart';
import '../ui/finance_screen.dart';
import '../ui/catalog_screen.dart';
import '../admin/access.dart';
import '../ui/admins/admins_screen.dart';
import '../ui/clients_screen.dart';
import '../ui/orders_screen.dart';
import '../ui/reviews_screen.dart';
import '../ui/queue_screen.dart';
import '../ui/specialists_screen.dart';
import '../ui/strings.dart';
import '../ui/support_queue_screen.dart';
import 'app_settings.dart';
import 'overview_screen.dart';
import 'control_section.dart';
import 'profile_screen.dart';
import '../ui/control_palette.dart';

/// Deep-violet sidebar measured from the canonical references (#402577 family),
/// primary accent #7939E4. Kept app-local: shared-package tokens stay untouched.
const _sidebarTop = Color(0xFF412778);
const _sidebarBottom = Color(0xFF3A1660);
const _accent = controlViolet;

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
    this.access,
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

  final ControlAccess? access; // `GET /control/me`: hides Administrators and the client card without permission
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<ControlShell> createState() => _ControlShellState();
}

class _ControlShellState extends State<ControlShell> {
  final GlobalKey<ScaffoldState> _compactScaffoldKey =
      GlobalKey<ScaffoldState>();
  /// Navigator of each section's content area (wide layout); one key per section so state is never shared.
  final Map<ControlSection, GlobalKey<NavigatorState>> _nestedKeys = {};
  GlobalKey<NavigatorState> _nestedKey(ControlSection section) => _nestedKeys.putIfAbsent(section, GlobalKey<NavigatorState>.new);
  ControlSection _section = ControlSection.overview;
  bool _collapsed = false;
  int _disputesSegment = 0; // 0 = disputes, 1 = support

  void _select(ControlSection section) => setState(() => _section = section);

  Future<void> _onBack(bool didPop, Object? result) => handleSectionBack(
    didPop: didPop,
    scaffold: _compactScaffoldKey.currentState,
    nested: _nestedKey(_section).currentState,
    atHome: _section == ControlSection.overview,
    goHome: () {
      if (mounted) _select(ControlSection.overview);
    },
  );

  void _openDisputesSupport(int segment) => setState(() {
    _section = ControlSection.disputesSupport;
    _disputesSegment = segment;
  });

  bool _isVisible(ControlSection section) => section.isVisible(
    hasOrders: widget.orders != null,
    hasCatalog: widget.catalog != null,
    showAdmins: widget.access?.showAdmins ?? true,
  );

  String _label(Strings s, ControlSection section) => s[section.labelKey];

  Widget _blocked(Strings s, ControlSection section, IconData icon, String bodyKey) =>
      BlockedScreen(icon: icon, title: _label(s, section), body: s[bodyKey]);

  Widget _body(Strings s, [ControlSection? only]) => switch (only ?? _section) {
    ControlSection.overview => OverviewScreen(
      disputes: widget.api,
      support: widget.support,
      orders: widget.orders,
      partners: widget.partners,
      catalog: widget.catalog,
      onDisputes: () => _openDisputesSupport(0),
      onSupport: () => _openDisputesSupport(1),
      onOrders: () => _select(ControlSection.orders),
    ),
    ControlSection.clients => ClientsScreen(
      key: const Key('section-clients'),
      api: widget.catalog!,
      access: widget.access,
      onGoHome: () => _select(ControlSection.overview),
      onGoSettings: () => _select(ControlSection.settings),
    ),
    ControlSection.business => BusinessScreen(
      key: const Key('section-business'),
      orders: widget.orders,
      partners: widget.partners,
      applications: widget.applications,
      onGoHome: () => _select(ControlSection.overview),
      onGoSettings: () => _select(ControlSection.settings),
    ),
    ControlSection.specialists => SpecialistsScreen(
      key: const Key('section-specialists'),
      api: widget.partners,
      orders: widget.orders,
      onGoHome: () => _select(ControlSection.overview),
      onGoSettings: () => _select(ControlSection.settings),
    ),
    ControlSection.orders => OrdersScreen(
      key: const Key('section-orders'),
      api: widget.orders!,
    ),
    ControlSection.catalog => CatalogScreen(
      key: const Key('section-catalog'),
      catalog: widget.catalog!, access: widget.access,
    ),
    ControlSection.finance => widget.orders != null
        ? FinanceScreen(
            key: const Key('section-finance'),
            api: widget.orders!,
            onGoHome: () => _select(ControlSection.overview),
            onGoSettings: () => _select(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.finance,
            Icons.account_balance_wallet_outlined,
            'blockedFinance',
          ),
    ControlSection.disputesSupport => Column(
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
                  onGoHome: () => _select(ControlSection.overview),
                  onGoSettings: () => _select(ControlSection.settings),
                )
              : SupportQueueScreen(
                  key: const Key('tab-body-support'),
                  api: widget.support,
                  onGoHome: () => _select(ControlSection.overview),
                  onGoSettings: () => _select(ControlSection.settings),
                ),
        ),
      ],
    ),
    ControlSection.reviews =>
      widget.reviews == null
          ? _blocked(s, ControlSection.reviews, Icons.star_outline, 'blockedReviews')
          : ReviewsScreen(
              key: const Key('section-reviews'),
              api: widget.reviews!,
              onGoHome: () => _select(ControlSection.overview),
              onGoSettings: () => _select(ControlSection.settings),
            ),
    ControlSection.marketing => widget.banners != null
        ? MarketingScreen(
            key: const Key('section-marketing'),
            api: widget.banners!,
            onGoHome: () => _select(ControlSection.overview),
            onGoSettings: () => _select(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.marketing,
            Icons.campaign_outlined,
            'blockedMarketing',
          ),
    ControlSection.analytics => widget.orders != null
        ? AnalyticsScreen(
            key: const Key('section-analytics'),
            api: widget.orders!,
            catalog: widget.catalog,
            partners: widget.partners, access: widget.access,
            onGoHome: () => _select(ControlSection.overview),
            onGoSettings: () => _select(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.analytics,
            Icons.analytics_outlined,
            'blockedAnalytics',
          ),
    ControlSection.geography => widget.catalog != null
        ? GeographyScreen(
            key: const Key('section-geography'),
            api: widget.catalog!, access: widget.access,
            onGoHome: () => _select(ControlSection.overview),
            onGoSettings: () => _select(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.geography,
            Icons.place_outlined,
            'blockedGeography',
          ),
    ControlSection.admins => widget.access?.showAdmins == true
        ? AdminsScreen(key: const Key('section-admins'), access: widget.access!)
        : _blocked(s, ControlSection.admins, Icons.admin_panel_settings_outlined, 'blockedAdmins'),
    ControlSection.settings => ProfileScreen(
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
    final destinations = ControlSection.values.where(_isVisible).toList();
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
                          _select(d);
                          if (popOnSelect) Navigator.of(context).pop();
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: collapsed ? 10 : 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: _section == d
                                ? _accent
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _section == d ? d.selectedIcon : d.icon,
                                size: 21,
                                color: _section == d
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
                                          color: _section == d
                                              ? Colors.white
                                              : Colors.white70,
                                          fontWeight: _section == d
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
              style: _section.hasOwnHeading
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
              onTap: () => _select(ControlSection.settings),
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
  Widget build(BuildContext context) => PopScope(canPop: false, onPopInvokedWithResult: _onBack, child: _layout(context));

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
                      Expanded(child: SectionStack(current: _section.index, count: ControlSection.values.length, navigatorKey: (i) => _nestedKey(ControlSection.values[i]), build: (i) => _body(s, ControlSection.values[i]))),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final primary = ControlSection.primaryMobile.where(_isVisible).toList();
        final primaryIndex = primary.indexOf(_section);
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
          body: SectionStack(current: _section.index, count: ControlSection.values.length, build: (i) => _body(s, ControlSection.values[i])),
          bottomNavigationBar: NavigationBar(
            selectedIndex: primaryIndex >= 0 ? primaryIndex : primary.length,
            onDestinationSelected: (index) {
              if (index < primary.length) {
                _select(primary[index]);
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
                  label: s.nav(d.labelKey),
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
