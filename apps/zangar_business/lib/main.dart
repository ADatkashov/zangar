import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/keystore_store.dart';
import 'auth/biz_auth.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'onboarding/onboarding_api.dart';
import 'shell/app_settings.dart';
import 'orders/orders_api.dart';
import 'services/services_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  await settings.load(); // local keystore read only
  final auth = BizAuth(session: session);
  final api = HttpOrdersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final services = HttpServicesApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final onboarding = OnboardingApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(BusinessApp(auth: auth, api: api, services: services, settings: settings, onboarding: onboarding));
  // Paint the welcome frame before a fast keystore read can replace the route.
  await WidgetsBinding.instance.endOfFrame;
  await auth.bootstrap();
}
