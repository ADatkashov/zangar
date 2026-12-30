import 'package:material_ui/material_ui.dart';

/// Sidebar order of Control Design V2; sections the reference does not show keep their place beside related ones.
/// The section stack also uses these indices to preserve nested navigation.
enum ControlSection {
  overview('tab-overview', 'tabOverview', Icons.home_outlined, Icons.home),
  orders('tab-orders', 'tabOrders', Icons.receipt_long_outlined, Icons.receipt_long),
  moderation('tab-moderation', 'tabModeration', Icons.visibility_outlined, Icons.visibility),
  business('tab-business', 'tabBusiness', Icons.business_outlined, Icons.business),
  specialists('tab-specialists', 'tabSpecialists', Icons.badge_outlined, Icons.badge),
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
  security('tab-security', 'tabSecurity', Icons.verified_user_outlined, Icons.verified_user);

  const ControlSection(this.key, this.labelKey, this.icon, this.selectedIcon);

  final String key;
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;

  static const primaryMobile = [overview, orders, moderation, clients];

  /// Menu visibility only. Each screen still enforces its own access policy.
  bool isVisible({
    required bool hasOrders,
    required bool hasCatalog,
    required bool showAdmins,
    bool hasModeration = false,
    bool hasAudit = false,
    bool hasNotifications = false,
    bool hasSecurity = false,
    bool showInfrastructure = false,
    bool showTrust = false,
    bool showRestrictions = false,
  }) => switch (this) {
    ControlSection.moderation => hasModeration,
    ControlSection.audit => hasAudit,
    ControlSection.notifications => hasNotifications,
    ControlSection.security => hasSecurity,
    ControlSection.orders => hasOrders,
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
