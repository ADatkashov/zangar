import 'package:material_ui/material_ui.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import 'automation_view.dart';
import 'budget_view.dart';
import 'calendar_view.dart';
import 'market_view.dart';
import 'partner_view.dart';
import 'spend_gate_screen.dart';

/// Index of the first operational tab; 0..4 are the Marketing Center tabs.
const firstOpsTab = 5;

const _opsTabs = [
  (label: 'mo.tabBudget', permission: Perm.marketingRead),
  (label: 'mo.tabCalendar', permission: Perm.marketingRead),
  (label: 'mo.tabAutomation', permission: Perm.marketingRead),
  (label: 'mo.tabPartners', permission: Perm.partnerLeads),
  (label: 'mo.tabMarket', permission: Perm.marketingRead),
];

/// Tab index to label key for the operational tabs the operator may open.
Map<int, String> opsTabsFor(BuildContext context, MarketingOps? ops) => {
  if (ops != null)
    for (final (i, t) in _opsTabs.indexed)
      if (AccessScope.can(context, t.permission)) firstOpsTab + i: t.label,
};

Widget opsTabBody(MarketingOps ops, int tab) => switch (tab - firstOpsTab) {
  0 => BudgetView(ops: ops),
  1 => MarketingCalendarView(api: ops.budget),
  2 => AutomationView(api: ops.automations),
  3 => PartnerView(api: ops.leads),
  _ => MarketView(api: ops.market),
};

/// Opens the spend gate of a paid campaign, or null when the operator has no access to it.
ValueChanged<MktCampaignRow>? spendGateOpener(BuildContext context, MarketingOps? ops) =>
    ops == null || !AccessScope.can(context, Perm.marketingRead)
    ? null
    : (row) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => SpendGateScreen(api: ops.budget, campaign: row)));
