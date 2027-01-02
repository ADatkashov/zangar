import 'package:material_ui/material_ui.dart';

import '../admin/access.dart';

/// Sidebar order of Control Design V2; sections the reference does not show keep their place beside related ones.
/// The section stack also uses these indices to preserve nested navigation.
enum ControlSection {
  overview('tab-overview', 'tabToday', Icons.home_outlined, Icons.home),
  orders('tab-orders', 'tabOrders', Icons.receipt_long_outlined, Icons.receipt_long),
  moderation('tab-moderation', 'tabNewCompanies', Icons.business_outlined, Icons.business),
  business('tab-business', 'tabBusiness', Icons.business_outlined, Icons.business),
  specialists('tab-specialists', 'tabSpecialists', Icons.build_outlined, Icons.build),
  catalog('tab-catalog', 'tabCatalog', Icons.inventory_2_outlined, Icons.inventory_2),
  homeScreen('tab-home-screen', 'tabHomeScreen', Icons.dashboard_customize_outlined, Icons.dashboard_customize),
  clients('tab-clients', 'tabClients', Icons.people_outline, Icons.people),
  finance('tab-finance', 'tabFinance', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet),
  marketing('tab-marketing', 'tabMarketing', Icons.campaign_outlined, Icons.campaign),
  analytics('tab-analytics', 'tabAnalytics', Icons.analytics_outlined, Icons.analytics),
  geography('tab-geography', 'tabGeography', Icons.place_outlined, Icons.place),
  reviews('tab-reviews', 'tabReviews', Icons.star_outline, Icons.star),
  disputesSupport('tab-disputes-support', 'tabDisputesSupport', Icons.support_agent_outlined, Icons.support_agent),
  admins('tab-admins', 'tabAdmins', Icons.admin_panel_settings_outlined, Icons.admin_panel_settings),
  restrictions('tab-restrictions', 'tabRestrictions', Icons.gavel_outlined, Icons.gavel),
  securityTrust('tab-trust', 'tabTrust', Icons.gpp_good_outlined, Icons.gpp_good),
  infrastructure(
    'tab-infrastructure',
    'tabInfrastructure',
    Icons.storage_outlined,
    Icons.storage,
  ),
  flags('tab-flags', 'tabFlags', Icons.flag_outlined, Icons.flag),
  audit('tab-audit', 'tabAudit', Icons.receipt_outlined, Icons.receipt),
  notifications('tab-notifications', 'tabNotifications', Icons.notifications_none, Icons.notifications),
  settings('tab-settings', 'tabSettings', Icons.settings_outlined, Icons.settings),
  security('tab-security', 'tabSecurity', Icons.verified_user_outlined, Icons.verified_user),
  /// The problem orders queue (`CT-V3` «Проблемные»): the order list held to the server's problem flag.
  problems('tab-problems', 'tabProblems', Icons.warning_amber_outlined, Icons.warning_amber),
  /// Phone only: the indicators that sit under Today on a wide screen.
  indicators('tab-indicators', 'tabIndicators', Icons.insights_outlined, Icons.insights),
  /// Phone only: the bottom tab «Поиск».
  search('tab-search', 'tabSearch', Icons.search, Icons.search);

  const ControlSection(this.key, this.labelKey, this.icon, this.selectedIcon);

  final String key;
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;

  /// Bottom tabs of `V3/NavBar/Control`, before «Ещё». The second one opens the first queue the operator may read
  /// ([queues]), so it stays when problem orders are not available.
  static const primaryMobile = [overview, problems, orders, search];

  /// Sections that count as «Очереди», in the order the tab picks its destination.
  static const queues = [problems, disputesSupport, moderation, specialists, reviews];

  /// Whether the operator may read what the section shows (ADR-016); any one of the listed permissions opens it.
  /// Empty: the section is open to every operator, or decides for itself (audit, administrators, restrictions, trust).
  List<String> get readPermissions => switch (this) {
    overview || orders || moderation || business || specialists || catalog || homeScreen || analytics ||
    geography || reviews || notifications || problems || indicators => const [Perm.ordersRead],
    search => const [Perm.ordersRead, Perm.clientsRead],
    disputesSupport => const [Perm.ordersRead, Perm.disputesResolve],
    clients => const [Perm.clientsRead],
    finance => const [Perm.financeRead],
    marketing => const [Perm.marketingRead],
    admins || restrictions || securityTrust || infrastructure || flags || audit || settings || security => const [],
  };

  /// Menu visibility only. Each screen still enforces its own access policy.
  bool isVisible({
    required bool hasOrders,
    required bool hasCatalog,
    required bool showAdmins,
    bool hasCompanyQueue = false,
    bool hasSpecialistQueue = false,
    bool hasAudit = false,
    bool hasNotifications = false,
    bool hasSecurity = false,
    bool showInfrastructure = false,
    bool showTrust = false,
    bool showRestrictions = false,
  }) => switch (this) {
    ControlSection.moderation => hasCompanyQueue,
    ControlSection.specialists => hasSpecialistQueue,
    ControlSection.audit => hasAudit,
    ControlSection.notifications => hasNotifications,
    ControlSection.security => hasSecurity,
    ControlSection.orders || ControlSection.problems => hasOrders,
    ControlSection.search => hasOrders || hasCatalog,
    ControlSection.clients ||
    ControlSection.catalog ||
    ControlSection.homeScreen => hasCatalog,
    ControlSection.admins => showAdmins,
    ControlSection.infrastructure => showInfrastructure,
    ControlSection.securityTrust => showTrust,
    ControlSection.restrictions => showRestrictions,
    _ => true,
  };
}
