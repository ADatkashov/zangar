import '../../catalog/catalog_api.dart';
import '../../catalog/service_editor_api.dart';
import '../../disputes/dispute_cases_api.dart';
import '../../disputes/disputes_api.dart';
import '../../finance/finance_api.dart';
import '../../geo/geo_api.dart';
import '../../analytics/analytics_reports_api.dart';
import '../../marketing/banners_api.dart';
import '../../orders/master_location_api.dart';
import '../../orders/orders_api.dart';
import '../../marketing/marketing_center_api.dart';
import '../../marketing/promo_edit_api.dart';
import '../../partners/partners_api.dart';
import '../../settings/platform_settings_api.dart';
import '../../specialists/specialist_profile_api.dart';

/// The editor, geography and marketing-center clients share the base URL and the authorized sender of the HTTP clients the
/// shell already holds. Until the shell injects them explicitly, a screen derives them here; fakes (tests) derive nothing,
/// so a screen given only a fake keeps its previous behaviour.
ServiceEditorApi? deriveServiceEditor(CatalogApi c) => c is HttpCatalogApi ? HttpServiceEditorApi(baseUrl: c.baseUrl, send: c.send) : null;

PartnersApi? derivePartners(CatalogApi c) => c is HttpCatalogApi ? HttpPartnersApi(baseUrl: c.baseUrl, send: c.send) : null;

GeoApi? deriveGeo(CatalogApi c) => c is HttpCatalogApi ? HttpGeoApi(baseUrl: c.baseUrl, send: c.send) : null;

MarketingCenterApi? deriveMarketingCenter(BannersApi b) => b is HttpBannersApi ? HttpMarketingCenterApi(baseUrl: b.baseUrl, send: b.send) : null;

PromoEditApi? derivePromoEdit(MarketingCenterApi c) => c is HttpMarketingCenterApi ? HttpPromoEditApi(baseUrl: c.baseUrl, send: c.send) : null;

AnalyticsReportsApi? deriveAnalyticsReports(ControlOrdersApi o) => o is HttpControlOrdersApi ? HttpAnalyticsReportsApi(baseUrl: o.baseUrl, send: o.send) : null;

PlatformSettingsApi? derivePlatformSettings(ControlOrdersApi o) => o is HttpControlOrdersApi ? HttpPlatformSettingsApi(baseUrl: o.baseUrl, send: o.send) : null;

FinanceApi? deriveFinance(ControlOrdersApi o) => o is HttpControlOrdersApi ? HttpFinanceApi(baseUrl: o.baseUrl, send: o.send) : null;

MasterLocationApi? deriveMasterLocation(ControlOrdersApi o) => o is HttpControlOrdersApi ? MasterLocationApi(baseUrl: o.baseUrl, send: o.send) : null;

DisputeCasesApi? deriveDisputeCases(DisputesApi d) => d is HttpDisputesApi ? HttpDisputeCasesApi(baseUrl: d.baseUrl, send: d.send) : null;

PartnersApi? derivePartnersOfOrders(ControlOrdersApi o) => o is HttpControlOrdersApi ? HttpPartnersApi(baseUrl: o.baseUrl, send: o.send) : null;

SpecialistProfileApi? deriveSpecialistProfile(ControlOrdersApi o) =>
    o is HttpControlOrdersApi ? HttpSpecialistProfileApi(baseUrl: o.baseUrl, send: o.send) : null;
