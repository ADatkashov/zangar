import 'package:material_ui/material_ui.dart';

/// Canonical sidebar order (CONTROL_IMPLEMENTATION_MATRIX.md §2).
/// The section stack also uses these indices to preserve nested navigation.
enum ControlSection {
  overview('tab-overview', 'tabOverview', Icons.home_outlined, Icons.home),
  clients('tab-clients', 'tabClients', Icons.people_outline, Icons.people),
  business(
    'tab-business',
    'tabBusiness',
    Icons.business_outlined,
    Icons.business,
  ),
  specialists(
    'tab-specialists',
    'tabSpecialists',
    Icons.badge_outlined,
    Icons.badge,
  ),
  orders(
    'tab-orders',
    'tabOrders',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
  ),
  catalog(
    'tab-catalog',
    'tabCatalog',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
  ),
  homeScreen(
    'tab-home-screen',
    'tabHomeScreen',
    Icons.dashboard_customize_outlined,
    Icons.dashboard_customize,
  ),
  finance(
    'tab-finance',
    'tabFinance',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
  ),
  disputesSupport(
    'tab-disputes-support',
    'tabDisputesSupport',
    Icons.support_agent_outlined,
    Icons.support_agent,
  ),
  reviews('tab-reviews', 'tabReviews', Icons.star_outline, Icons.star),
  marketing(
    'tab-marketing',
    'tabMarketing',
    Icons.campaign_outlined,
    Icons.campaign,
  ),
  analytics(
    'tab-analytics',
    'tabAnalytics',
    Icons.analytics_outlined,
    Icons.analytics,
  ),
  geography('tab-geography', 'tabGeography', Icons.place_outlined, Icons.place),
  admins(
    'tab-admins',
    'tabAdmins',
    Icons.admin_panel_settings_outlined,
    Icons.admin_panel_settings,
  ),
  infrastructure(
    'tab-infrastructure',
    'tabInfrastructure',
    Icons.storage_outlined,
    Icons.storage,
  ),
  settings(
    'tab-settings',
    'tabSettings',
    Icons.settings_outlined,
    Icons.settings,
  );

  const ControlSection(this.key, this.labelKey, this.icon, this.selectedIcon);

  final String key;
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;

  static const primaryMobile = [overview, business, orders, disputesSupport];

  bool get hasOwnHeading => this != overview && this != orders;

  /// Menu visibility only. Each screen still enforces its own access policy.
  bool isVisible({
    required bool hasOrders,
    required bool hasCatalog,
    required bool showAdmins,
    bool showInfrastructure = false,
  }) => switch (this) {
    ControlSection.orders => hasOrders,
    ControlSection.clients ||
    ControlSection.catalog ||
    ControlSection.homeScreen => hasCatalog,
    ControlSection.admins => showAdmins,
    ControlSection.infrastructure => showInfrastructure,
    _ => true,
  };
}
