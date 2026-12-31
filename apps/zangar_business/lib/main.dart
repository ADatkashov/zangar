import 'dart:async';

import 'package:zangar_observability/zangar_observability.dart' as obs;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_push/zangar_push.dart';

import 'access/partner_access.dart';
import 'app.dart';
import 'auth/keystore_store.dart';
import 'beauty/alerts/beauty_push.dart';
import 'beauty/beauty_workspace.dart';
import 'auth/biz_auth.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'onboarding/onboarding_api.dart';
import 'realtime/business_realtime.dart';
import 'shell/app_settings.dart';
import 'orders/order_completion_api.dart';
import 'services/services_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final diag = obs.Diagnostics(obs.Application.business)..install();
  final store = KeystoreStore();
  final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
  final settings = AppSettings(store: store);
  session.language = () => appLanguage(settings.locale?.languageCode);
  await settings.load(); // local keystore read only
  // Push is optional: without ZANGAR_FIREBASE_* defines it stays off and the app keeps its 45 s polling.
  late final PushService push;
  PushService? beautyPush;
  final auth = BizAuth(session: session, beforeSignOut: () async {
    // Beauty first: the primary client then invalidates the token.
    await beautyPush?.beforeSignOut();
    await push.beforeSignOut();
  });
  final transport = FirebaseTransport(onFirebaseReady: diag.restore);
  push = PushService(
    app: PushApp.business,
    enabled: true,
    transport: transport,
    api: PushApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send)),
    storage: const SecurePushStorage(),
    locale: () => appLanguage(settings.locale?.languageCode),
  );
  unawaited(push.start());
  // The Beauty service accepts Android devices only, so iOS does not register there.
  if (AppConfig.beautyUrl.isNotEmpty && defaultTargetPlatform == TargetPlatform.android) {
    beautyPush = beautyPushService(
      primary: push,
      transport: transport,
      api: PushApi(baseUrl: AppConfig.beautyUrl, send: diag.instrument(session.send)),
      storage: const SecurePushStorage(),
      locale: () => appLanguage(settings.locale?.languageCode),
    );
    unawaited(beautyPush.start());
  }
  settings.addListener(() {
    unawaited(push.languageChanged());
    unawaited(beautyPush?.languageChanged());
  });
  final api = CompletableOrdersApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send), readSelfId: () => session.userId);
  final onboarding = OnboardingApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send));
  final services = HttpServicesApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send), companyCity: () async => (await onboarding.partnerProfile())['city'] as String?);
  // A partner sign-up link is usually opened before sign-in: a guest's requests then go without a token.
  final anonymous = http.Client();
  final links = DeepLinkApi(
    baseUrl: AppConfig.homeServicesUrl,
    send: (build) async => auth.phase == BizAuthPhase.signedIn
        ? diag.instrument(session.send)(build)
        : http.Response.fromStream(await anonymous.send(build())),
  );
  // Biometric lock (optional): while locked, the stored session is not used.
  final lock = AppLock(session: session, store: store);
  await lock.start();
  final beauty = AppConfig.beautyUrl.isEmpty
      ? null
      : BeautyWorkspace.http(beautyUrl: AppConfig.beautyUrl, homeServicesUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send), store: store, onboarding: onboarding, push: beautyPush);
  runApp(BusinessApp(links: links, beauty: beauty, realtime: businessRealtime(session), lock: lock, auth: auth, api: api, services: services, settings: settings, onboarding: onboarding, push: push, access: HttpPartnerAccessApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send))));
  // Paint the welcome frame before a fast keystore read can replace the route.
  await WidgetsBinding.instance.endOfFrame;
  await lock.whenUnlocked();
  await diag.measure(obs.Operation.auth, () => auth.bootstrap());
}
