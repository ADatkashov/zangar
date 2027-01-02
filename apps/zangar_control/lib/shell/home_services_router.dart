import 'package:material_ui/material_ui.dart';

import '../events/events_api.dart';
import '../notifications/control_notifications_api.dart';
import '../ui/admins/admins_screen.dart';
import '../ui/admins/audit_view.dart';
import '../ui/moderation_screen.dart';
import '../ui/notifications_screen.dart';
import '../admin/access.dart';
import '../ui/restrictions/restrictions_screen.dart';
import 'control_backends.dart';
import 'security_section.dart';
import '../ui/analytics_screen.dart';
import '../ui/blocked_screen.dart';
import '../ui/business_screen.dart';
import '../ui/catalog_screen.dart';
import '../ui/clients_screen.dart';
import '../ui/finance_screen.dart';
import '../ui/geography_screen.dart';
import '../ui/home/home_management_screen.dart';
import '../ui/marketing_screen.dart';
import '../ui/orders_screen.dart';
import '../ui/reviews_screen.dart';
import '../ui/security_trust/trust_section.dart';
import '../ui/moderation_specialist_view.dart';
import '../ui/strings.dart';
import 'control_section.dart';
import 'search_screen.dart';
import 'shell_layout.dart';
import 'home_services_backends.dart';
import 'disputes_support_section.dart';
import 'overview_screen.dart';
import 'profile_screen.dart';
import 'unsaved_guard.dart';

/// Section bodies of the Home Services direction, the console's default one. Other directions are
/// [ControlDomain] modules and never appear here.
class HomeServicesRouter {
  const HomeServicesRouter({
    required this.shell,
    required this.go,
    required this.openDisputes,
    required this.disputesSegment,
    required this.onSegment,
    required this.homeDraft,
    this.accountElsewhere = false,
  });

  /// The security section is on this direction's menu.
  final bool accountElsewhere;

  final HomeServicesBackends shell;
  final ValueChanged<ControlSection> go;
  final ValueChanged<int> openDisputes;
  final int disputesSegment;
  final ValueChanged<int> onSegment;
  final SectionDraftGuard homeDraft;

  Widget _blocked(Strings s, ControlSection section, IconData icon, String bodyKey) =>
      BlockedScreen(icon: icon, title: s[section.labelKey], body: s[bodyKey]);

  Widget _overview(Strings s, OverviewBlocks blocks) => OverviewScreen(
      blocks: blocks,
      disputes: shell.api,
      support: shell.support,
      orders: shell.orders,
      partners: shell.partners,
      catalog: shell.catalog,
      applications: shell.applications,
      reviews: shell.reviews,
      events: shell.orders is EventsApi ? shell.orders! as EventsApi : null,
      onCompanies: () => go(ControlSection.moderation),
      onSpecialists: () => go(ControlSection.specialists),
      onReviews: () => go(ControlSection.reviews),
      onDisputes: () => openDisputes(0),
      onSupport: () => openDisputes(1),
      onOrders: () => go(ControlSection.orders),
      onProblems: () => go(ControlSection.problems),
      quick: [
        for (final section in const [
          ControlSection.reviews,
          ControlSection.business,
          ControlSection.catalog,
          ControlSection.disputesSupport,
          ControlSection.admins,
        ])
          if (section.isVisible(
            hasOrders: shell.orders != null,
            hasCatalog: shell.catalog != null,
            showAdmins: shell.access?.showAdmins ?? true,
          ))
            (id: section.name, label: s[section.labelKey], icon: section.icon, onTap: () => go(section)),
      ],
    );

  Widget build(Strings s, ControlSection section) => switch (section) {
    ControlSection.overview => Builder(
      builder: (context) => _overview(s, isShellCompact(context) ? OverviewBlocks.board : OverviewBlocks.all),
    ),
    ControlSection.indicators => _overview(s, OverviewBlocks.indicators),
    ControlSection.problems => OrdersScreen(
      key: const Key('section-problems'),
      api: shell.orders!,
      problemsOnly: true,
    ),
    ControlSection.search => Builder(
      key: const Key('section-search'),
      builder: (context) => SearchScreen(
        orders: shell.orders,
        catalog: shell.catalog,
        partners: shell.partners,
        access: shell.access,
      ),
    ),
    // Specialist requests and review insights come from the tree, like on their own screens.
    ControlSection.moderation => Builder(
      key: const Key('section-moderation'),
      builder: (context) => ModerationScreen(applications: shell.applications!),
    ),
    ControlSection.audit => shell.access?.admin != null
        ? AuditView(key: const Key('section-audit'), api: shell.access!.admin!)
        : const SizedBox.shrink(),
    ControlSection.notifications => shell.orders is ControlNotificationsApi
        ? NotificationsScreen(key: const Key('section-notifications'), api: shell.orders! as ControlNotificationsApi, orders: shell.orders!)
        : const SizedBox.shrink(),
    ControlSection.security => shell.accountSecurity != null
        ? SecuritySection(
            key: const Key('section-security'),
            api: shell.accountSecurity!,
            settings: shell.settings,
            onSignOut: shell.onSignOut,
          )
        : const SizedBox.shrink(),
    ControlSection.restrictions => Builder(
      key: const Key('section-restrictions'),
      builder: (context) {
        final api = ControlBackends.maybeOf(context)?.restrictions;
        final access = shell.access;
        return api == null || access == null
            ? const SizedBox.shrink()
            : RestrictionsScreen(api: api, kinds: [
                if (access.can(Perm.clientsBlock)) 'client',
                if (access.can(Perm.catalogWrite)) 'specialist',
              ]);
      },
    ),
    ControlSection.securityTrust => Builder(
      key: const Key('section-trust'),
      builder: (context) {
        final api = ControlBackends.maybeOf(context)?.trust;
        final access = shell.access;
        return api == null || access == null
            ? const SizedBox.shrink()
            : TrustSection(
                api: api,
                access: access,
                catalog: shell.catalog,
                verification: ControlBackends.maybeOf(context)?.verification,
              );
      },
    ),
    // Platform-wide, so the shell builds it itself for every direction.
    ControlSection.flags || ControlSection.infrastructure => const SizedBox.shrink(),
    ControlSection.clients => ClientsScreen(
      key: const Key('section-clients'),
      api: shell.catalog!,
      access: shell.access,
      onGoHome: () => go(ControlSection.overview),
      onGoSettings: () => go(ControlSection.settings),
    ),
    ControlSection.business => BusinessScreen(
      key: const Key('section-business'),
      orders: shell.orders,
      partners: shell.partners,
      applications: shell.applications,
      onGoHome: () => go(ControlSection.overview),
      onGoSettings: () => go(ControlSection.settings),
    ),
    ControlSection.specialists => Builder(
      key: const Key('section-specialists'),
      // The queue of connection requests (127:246117); the directory is a tab of «Companies».
      builder: (context) => Scaffold(
        body: SpecialistModerationView(api: ControlBackends.maybeOf(context)!.specialistRequests!, tabs: const [], partners: shell.partners),
      ),
    ),
    ControlSection.orders => OrdersScreen(
      key: const Key('section-orders'),
      api: shell.orders!,
    ),
    ControlSection.catalog => CatalogScreen(
      key: const Key('section-catalog'),
      catalog: shell.catalog!, access: shell.access,
    ),
    ControlSection.homeScreen => shell.home != null && shell.catalog != null
        ? HomeManagementScreen(
            key: const Key('section-home-screen'),
            api: shell.home!,
            catalog: shell.catalog!,
            banners: shell.banners,
            guard: homeDraft,
            onGoHome: () => go(ControlSection.overview),
            onGoSettings: () => go(ControlSection.settings),
            onGoMarketing: shell.banners == null ? null : () => go(ControlSection.marketing),
          )
        : _blocked(s, ControlSection.homeScreen, Icons.dashboard_customize_outlined, 'blockedHomeScreen'),
    ControlSection.finance => shell.orders != null
        ? FinanceScreen(
            key: const Key('section-finance'),
            api: shell.orders!,
            onGoHome: () => go(ControlSection.overview),
            onGoSettings: () => go(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.finance,
            Icons.account_balance_wallet_outlined,
            'blockedFinance',
          ),
    ControlSection.disputesSupport => DisputesSupportSection(
      key: const Key('section-disputes-support'),
      disputes: shell.api,
      support: shell.support,
      segment: disputesSegment,
      onSegment: onSegment,
      onGoHome: () => go(ControlSection.overview),
      onGoSettings: () => go(ControlSection.settings),
    ),
    ControlSection.reviews =>
      shell.reviews == null
          ? _blocked(s, ControlSection.reviews, Icons.star_outline, 'blockedReviews')
          : ReviewsScreen(
              key: const Key('section-reviews'),
              api: shell.reviews!,
              partners: shell.partners,
              onGoHome: () => go(ControlSection.overview),
              onGoSettings: () => go(ControlSection.settings),
            ),
    ControlSection.marketing => shell.banners != null
        ? MarketingScreen(
            key: const Key('section-marketing'),
            api: shell.banners!,
            onGoHome: () => go(ControlSection.overview),
            onGoSettings: () => go(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.marketing,
            Icons.campaign_outlined,
            'blockedMarketing',
          ),
    ControlSection.analytics => shell.orders != null
        ? AnalyticsScreen(
            key: const Key('section-analytics'),
            api: shell.orders!,
            catalog: shell.catalog,
            partners: shell.partners, access: shell.access,
            onGoHome: () => go(ControlSection.overview),
            onGoSettings: () => go(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.analytics,
            Icons.analytics_outlined,
            'blockedAnalytics',
          ),
    ControlSection.geography => shell.catalog != null
        ? GeographyScreen(
            key: const Key('section-geography'),
            api: shell.catalog!, access: shell.access,
            onGoHome: () => go(ControlSection.overview),
            onGoSettings: () => go(ControlSection.settings),
          )
        : _blocked(
            s,
            ControlSection.geography,
            Icons.place_outlined,
            'blockedGeography',
          ),
    ControlSection.admins => shell.access?.showAdmins == true
        ? AdminsScreen(key: const Key('section-admins'), access: shell.access!)
        : _blocked(s, ControlSection.admins, Icons.admin_panel_settings_outlined, 'blockedAdmins'),
    ControlSection.settings => ProfileScreen(
      accountElsewhere: accountElsewhere,
      settings: shell.settings,
      onSignOut: shell.onSignOut,
      catalog: shell.catalog,
      orders: shell.orders,
    ),
  };
}
