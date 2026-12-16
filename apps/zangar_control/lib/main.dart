import 'applications/applications_api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/control_auth.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'shell/app_settings.dart';
import 'disputes/disputes_api.dart';
import 'catalog/catalog_api.dart';
import 'orders/orders_api.dart';
import 'account/account_security_api.dart';
import 'marketing/banners_api.dart';
import 'reviews/reviews_api.dart';
import 'partners/partners_api.dart';
import 'support/support_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  await settings.load(); // local keystore read only
  final auth = ControlAuth(session: session);
  final api = HttpDisputesApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final partners = HttpPartnersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final support = HttpSupportApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final orders = HttpControlOrdersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final catalog = HttpCatalogApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final applications = ApplicationsApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final reviews = HttpReviewsApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final banners = HttpBannersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final accountSecurity = HttpAccountSecurityApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(ControlApp(applications: applications, auth: auth, api: api, partners: partners, support: support, orders: orders, catalog: catalog, reviews: reviews, banners: banners, accountSecurity: accountSecurity, settings: settings));
  await auth.bootstrap();
}
