import 'dart:async';

import 'package:zangar_observability/zangar_observability.dart' as obs;

import 'account/http_account_api.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';

import 'app.dart';
import 'booking/http_backend.dart';
import 'auth/auth_controller.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'beauty/beauty_module.dart';
import 'beauty/push_fan_out.dart';
import 'config.dart';
import 'orders/chat_services.dart';
import 'realtime/realtime_client.dart';
import 'shell/address_book.dart';
import 'shell/app_settings.dart';
import 'shell/navigator_store.dart';
import 'shell/notification_center.dart';
import 'shell/support_center.dart';
import 'shell/user_profile.dart';
import 'verticals/vertical_module.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final diag = obs.Diagnostics(obs.Application.client)..install();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  session.language = () => appLanguage(settings.locale?.languageCode);
  // Push is optional: without ZANGAR_FIREBASE_* defines it stays off and the app keeps polling.
  late final PushService push;
  final controller = AuthController(
    session: session,
    warmUp: IdentityWarmUp(probe: AppConfig.warmUpProbe()),
    beforeLogout: () => push.beforeSignOut(),
  );
  final anonymous = http.Client();
  // Guest Mode transport: signed-in traffic rides the SDK session (Bearer + refresh-once); guests send
  // public reads anonymously — no Authorization header is forged and no fake token exists.
  final backend = HttpBackend(
    baseUrl: AppConfig.homeServicesUrl,
    send: (build) async =>
        controller.phase == SignInPhase.signedIn ? diag.instrument(session.send)(build) : http.Response.fromStream(await anonymous.send(build())),
  );
  // Beauty exists only in builds that know its service (the server still decides whether it is offered).
  const beautyUrl = AppConfig.beautyUrl;
  final homePush = PushApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send));
  final modules = [
    if (beautyUrl.isNotEmpty)
      BeautyModule(ClientBeautyApi(BeautyTransport(
        baseUrl: beautyUrl,
        send: (build) async =>
            controller.phase == SignInPhase.signedIn ? diag.instrument(session.send)(build) : http.Response.fromStream(await anonymous.send(build())),
      ))),
  ];
  push = PushService(
    app: PushApp.client,
    enabled: true,
    transport: FirebaseTransport(onFirebaseReady: diag.restore),
    api: beautyUrl.isEmpty
        ? homePush
        : FanOutPushApi(baseUrl: homePush.baseUrl, send: homePush.send, secondary: PushApi(baseUrl: beautyUrl, send: diag.instrument(session.send))),
    storage: const SecurePushStorage(),
    locale: () => appLanguage(settings.locale?.languageCode),
  );
  unawaited(push.start());
  settings.addListener(() => unawaited(push.languageChanged()));
  final addresses = AddressBook(store: store, remote: backend);
  final profile = UserProfile(remote: backend, account: HttpAccountApi.of(backend));
  final notifications = NotificationCenter(remote: backend);
  final support = SupportCenter(remote: backend);
  await Future.wait([settings.load(), addresses.load()]); // local keystore reads only: no network
  final maps = MapsLauncher(store: SecureNavigatorStore(store));
  // Biometric lock (optional): while locked, the stored session is not used.
  final lock = AppLock(session: session, store: store);
  await lock.start();
  final realtime = createRealtimeClient(serviceUrl: AppConfig.homeServicesUrl, session: session, lock: lock);
  final chat = clientChatServices(serviceUrl: AppConfig.homeServicesUrl, session: session, store: store);
  runApp(ZangarApp(verticals: VerticalRegistry(modules), chat: chat, lock: lock, maps: maps, controller: controller, catalog: backend, api: backend, settings: settings, addresses: addresses, profile: profile, notifications: notifications, push: push, support: support, realtime: realtime));
  await lock.whenUnlocked();
  await diag.measure(obs.Operation.auth, () => controller.bootstrap()); // restores the Keystore session without network
}
