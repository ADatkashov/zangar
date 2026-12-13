import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'app.dart';
import 'booking/http_backend.dart';
import 'auth/auth_controller.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'shell/address_book.dart';
import 'shell/app_settings.dart';
import 'shell/notification_center.dart';
import 'shell/support_center.dart';
import 'shell/user_profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  final controller = AuthController(session: session, warmUp: IdentityWarmUp(probe: AppConfig.warmUpProbe()));
  final anonymous = http.Client();
  // Guest Mode transport: signed-in traffic rides the SDK session (Bearer + refresh-once); guests send
  // public reads anonymously — no Authorization header is forged and no fake token exists.
  final backend = HttpBackend(
    baseUrl: AppConfig.homeServicesUrl,
    send: (build) async =>
        controller.phase == SignInPhase.signedIn ? session.send(build) : http.Response.fromStream(await anonymous.send(build())),
  );
  final addresses = AddressBook(store: store, remote: backend);
  final profile = UserProfile(remote: backend);
  final notifications = NotificationCenter(remote: backend);
  final support = SupportCenter(remote: backend);
  await Future.wait([settings.load(), addresses.load()]); // local keystore reads only: no network
  runApp(ZangarApp(controller: controller, catalog: backend, api: backend, settings: settings, addresses: addresses, profile: profile, notifications: notifications, support: support));
  await controller.bootstrap(); // restores the Keystore session without network
}
