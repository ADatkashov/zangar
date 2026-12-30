import '../marketing_center_api.dart';
import 'automation_api.dart';
import 'budget_api.dart';
import 'market_api.dart';
import 'ops_http.dart';
import 'partner_leads_api.dart';

/// The operational marketing clients, derived from the Marketing Center client the shell already holds.
class MarketingOps {
  MarketingOps(OpsHttp http, this.center)
    : budget = BudgetApi(http),
      automations = AutomationApi(http),
      leads = PartnerLeadsApi(http),
      market = MarketApi(http);

  static MarketingOps? of(MarketingCenterApi? center) {
    final http = OpsHttp.of(center);
    return http == null ? null : MarketingOps(http, center!);
  }

  final MarketingCenterApi center;
  final BudgetApi budget;
  final AutomationApi automations;
  final PartnerLeadsApi leads;
  final MarketApi market;
}
