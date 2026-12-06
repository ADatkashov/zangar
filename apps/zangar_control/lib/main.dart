import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/control_auth.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'disputes/disputes_api.dart';
import 'partners/partners_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = IdentitySession(config: AppConfig.identity(), store: KeystoreStore(), browser: WebAuthBrowser());
  final auth = ControlAuth(session: session);
  final api = HttpDisputesApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  final partners = HttpPartnersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(ControlApp(auth: auth, api: api, partners: partners));
  await auth.bootstrap();
}
