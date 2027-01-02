import 'dart:async';

import 'package:zangar_observability/zangar_observability.dart' as obs;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_push/zangar_push.dart';

import 'app.dart';
import 'auth/keystore_store.dart';
import 'auth/pro_auth.dart';
import 'auth/web_auth_browser.dart';
import 'beauty/push.dart';
import 'beauty/workspaces.dart';
import 'config.dart';
import 'jobs/chat_services.dart';
import 'jobs/location_api.dart';
import 'location/device_position.dart';
import 'location/location_sharing.dart';
import 'realtime.dart';
import 'shell/app_settings.dart';
import 'jobs/jobs_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final diag = obs.Diagnostics(obs.Application.pro)..install();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  session.language = () => appLanguage(settings.locale?.languageCode);
  await settings.load(); // local keystore read only
  final beauty = AppConfig.beautyUrl.isEmpty
      ? null
      : BeautyWorkspace.http(
          beautyUrl: AppConfig.beautyUrl,
          homeServicesUrl: AppConfig.homeServicesUrl,
          send: diag.instrument(session.send),
          store: store,
        );
  // Push is optional: without a google-services.json in the build it stays off and the app keeps its 45 s polling.
  late final PushService push;
  late final LocationSharing sharing;
  final auth = ProAuth(
    session: session,
    beforeSignOut: () async {
      await sharing.shutdown(); // while the session can still delete the point
      await push.beforeSignOut();
    },
  );
  push = PushService(
    app: PushApp.pro,
    enabled: true,
    transport: FirebaseTransport(onFirebaseReady: diag.restore),
    api: beauty == null
        ? PushApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send))
        : ProPushApi(
            baseUrl: AppConfig.homeServicesUrl,
            send: diag.instrument(session.send),
            beauty: beauty.pushApi,
            hasBeauty: () => beauty.isSpecialist,
          ),
    storage: const SecurePushStorage(),
    locale: () => appLanguage(settings.locale?.languageCode),
  );
  unawaited(push.start());
  settings.addListener(() => unawaited(push.languageChanged()));
  final api = HttpJobsApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send));
  final realtime = proRealtime(session, AppConfig.homeServicesUrl);
  sharing = LocationSharing(
    api: HttpLocationApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send)),
    source: const DevicePositionSource(),
    jobs: api.list,
    realtime: realtime,
  );
  // Biometric lock (optional): while locked, the stored session is not used.
  final lock = AppLock(session: session, store: store);
  await lock.start();
  final chat = proChatServices(serviceUrl: AppConfig.homeServicesUrl, session: session, store: store);
  runApp(
    ProApp(beauty: beauty, chat: chat, lock: lock, auth: auth, api: api, settings: settings, push: push, realtime: realtime, sharing: sharing),
  );
  await lock.whenUnlocked();
  await diag.measure(obs.Operation.auth, () => auth.bootstrap());
}
