import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_push/zangar_push.dart';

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
  // Push is optional: without ZANGAR_FIREBASE_* defines it stays off and the app keeps its 45 s polling.
  const pushConfig = PushConfig.fromEnvironment();
  late final PushService push;
  final auth = ProAuth(session: session, beforeSignOut: () => push.beforeSignOut());
  push = PushService(
    app: PushApp.pro,
    enabled: pushConfig.isConfigured,
    transport: FirebaseTransport(pushConfig),
    api: PushApi(baseUrl: AppConfig.homeServicesUrl, send: session.send),
    storage: const SecurePushStorage(),
    locale: () => settings.locale?.languageCode ?? 'ru',
  );
  unawaited(push.start());
  final api = HttpJobsApi(baseUrl: AppConfig.homeServicesUrl, send: session.send);
  runApp(ProApp(auth: auth, api: api, settings: settings, push: push));
  await auth.bootstrap();
}
