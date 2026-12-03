import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/auth_controller.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = IdentitySession(config: AppConfig.identity(), store: KeystoreStore(), browser: WebAuthBrowser());
  final controller = AuthController(session: session, warmUp: IdentityWarmUp(probe: AppConfig.warmUpProbe()));
  runApp(ZangarApp(controller: controller));
  await controller.bootstrap(); // restores the Keystore session without network
}
