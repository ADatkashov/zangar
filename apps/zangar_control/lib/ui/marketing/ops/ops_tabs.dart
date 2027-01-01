import 'package:material_ui/material_ui.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../form_page.dart';
import '../../localization/loc.dart';
import 'agents_view.dart';
import 'ai_settings_view.dart';
import 'audience_view.dart';
import 'automation_view.dart';
import 'budget_view.dart';
import 'calendar_view.dart';
import 'campaign_detail_screen.dart';
import 'campaign_form.dart';
import 'content_view.dart';
import 'growth_view.dart';
import 'links_view.dart';
import 'market_view.dart';
import 'partner_view.dart';
import 'providers_view.dart';
import 'store_view.dart';

/// Index of the first operational tab; 0..4 are the Marketing Center tabs.
const firstOpsTab = 5;

const _opsTabs = [
  (label: 'mo.tabBudget', permission: Perm.marketingRead),
  (label: 'mo.tabCalendar', permission: Perm.marketingRead),
  (label: 'mo.tabAutomation', permission: Perm.marketingRead),
  (label: 'mo.tabPartners', permission: Perm.partnerLeads),
  (label: 'mo.tabMarket', permission: Perm.marketingRead),
  (label: 'mg.tab', permission: Perm.marketingRead),
  (label: 'ma.tabAgents', permission: Perm.marketingRead),
  (label: 'ma.tabProviders', permission: Perm.marketingRead),
  (label: 'mct.tab', permission: Perm.marketingRead),
  (label: 'mau.tab', permission: Perm.marketingRead),
  (label: 'mk.link.tab', permission: Perm.marketingRead),
  (label: 'mk.store.tab', permission: Perm.marketingRead),
  (label: 'mk.ai.tab', permission: Perm.marketingRead),
];

/// Tab index to label key for the operational tabs the operator may open.
Map<int, String> opsTabsFor(BuildContext context, MarketingOps? ops) => {
  if (ops != null)
    for (final (i, t) in _opsTabs.indexed)
      if (AccessScope.can(context, t.permission)) firstOpsTab + i: t.label,
};

Widget opsTabBody(MarketingOps ops, int tab) => switch (tab - firstOpsTab) {
  0 => BudgetView(ops: ops),
  1 => MarketingCalendarView(api: ops.budget, content: ops.content),
  2 => AutomationView(ops: ops),
  3 => PartnerView(api: ops.leads, options: ops.options),
  4 => MarketView(api: ops.market),
  5 => GrowthView(api: ops.growth),
  6 => AgentsView(ops: ops),
  7 => ProvidersView(api: ops.providers, center: ops.center),
  8 => ContentView(ops: ops),
  9 => AudienceView(api: ops.audience, options: ops.options),
  10 => LinksView(ops: ops),
  11 => StoreView(api: ops.store, options: ops.options),
  _ => AiSettingsView(api: ops.aiSettings),
};

/// Opens the create form ([row] null) or one campaign.
Future<void> openCampaign(
  BuildContext context,
  MarketingOps ops,
  MktCampaignRow? row,
) async {
  if (row == null) {
    await pushFormPage(context, CampaignForm(ops: ops), phoneTitle: Loc.of(context)['mk.camp.create']);
  } else {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CampaignDetailScreen(ops: ops, row: row),
      ),
    );
  }
}
