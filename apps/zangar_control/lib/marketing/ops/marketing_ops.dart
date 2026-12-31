import '../marketing_center_api.dart';
import 'agents_api.dart';
import 'audience_api.dart';
import 'automation_api.dart';
import 'budget_api.dart';
import 'content_api.dart';
import 'growth_api.dart';
import 'market_api.dart';
import 'ops_http.dart';
import 'partner_leads_api.dart';
import 'providers_api.dart';

/// The operational marketing clients, derived from the Marketing Center client the shell already holds.
class MarketingOps {
  MarketingOps(OpsHttp http, this.center)
    : budget = BudgetApi(http),
      automations = AutomationApi(http),
      leads = PartnerLeadsApi(http),
      market = MarketApi(http),
      growth = GrowthApi(http),
      agents = AgentsApi(http),
      content = ContentApi(http),
      providers = ProvidersApi(http),
      audience = AudienceApi(http);

  static MarketingOps? of(MarketingCenterApi? center) {
    final http = OpsHttp.of(center);
    return http == null ? null : MarketingOps(http, center!);
  }

  final MarketingCenterApi center;
  final BudgetApi budget;
  final AutomationApi automations;
  final PartnerLeadsApi leads;
  final MarketApi market;
  final GrowthApi growth;
  final AgentsApi agents;
  final ContentApi content;
  final ProvidersApi providers;
  final AudienceApi audience;
}
