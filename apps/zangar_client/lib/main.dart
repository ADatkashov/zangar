import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'booking/http_backend.dart';
import 'auth/auth_controller.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = IdentitySession(config: AppConfig.identity(), store: KeystoreStore(), browser: WebAuthBrowser());
  final controller = AuthController(session: session, warmUp: IdentityWarmUp(probe: AppConfig.warmUpProbe()));
  final backend = HttpBackend(baseUrl: AppConfig.homeServicesUrl, send: session.send); // Bearer token from the shared SDK
  runApp(ZangarApp(controller: controller, catalog: backend, api: backend));
  await controller.bootstrap(); // restores the Keystore session without network
}
