import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'auth/keystore_store.dart';
import 'auth/biz_auth.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'orders/orders_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = IdentitySession(config: AppConfig.identity(), store: KeystoreStore(), browser: WebAuthBrowser());
  final auth = BizAuth(session: session);
  final api = HttpOrdersApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(BusinessApp(auth: auth, api: api));
  await auth.bootstrap();
}
