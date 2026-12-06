import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/keystore_store.dart';
import 'auth/pro_auth.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'shell/app_settings.dart';
import 'jobs/jobs_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  await settings.load(); // local keystore read only
  final auth = ProAuth(session: session);
  final api = HttpJobsApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(ProApp(auth: auth, api: api, settings: settings));
  await auth.bootstrap();
}
