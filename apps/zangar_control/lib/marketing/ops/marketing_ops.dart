import '../marketing_center_api.dart';
import 'agents_api.dart';
import 'ai_settings_api.dart';
import 'audience_api.dart';
import 'automation_api.dart';
import 'budget_api.dart';
import 'campaigns_api.dart';
import 'content_api.dart';
import 'growth_api.dart';
import 'links_api.dart';
import 'market_api.dart';
import 'ops_http.dart';
import 'options_api.dart';
import 'partner_leads_api.dart';
import 'providers_api.dart';
import 'store_api.dart';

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
      audience = AudienceApi(http),
      campaigns = CampaignsApi(http),
      links = LinksApi(http),
      store = StoreApi(http),
      aiSettings = AiSettingsApi(http),
      options = OptionsApi(http);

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
  final CampaignsApi campaigns;
  final LinksApi links;
  final StoreApi store;
  final AiSettingsApi aiSettings;
  final OptionsApi options;
}
