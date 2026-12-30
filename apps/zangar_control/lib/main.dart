import 'dart:async';

import 'package:zangar_observability/zangar_observability.dart' as obs;

import 'admin/access.dart';
import 'orders/orders_page_api.dart';
import 'reviews/review_insights_api.dart';
import 'restrictions/restrictions_api.dart';
import 'security_trust/trust_api.dart';
import 'verification/verification_api.dart';
import 'specialists/specialist_profile_api.dart';
import 'specialists/specialist_requests_api.dart';
import 'admin/admin_api.dart';
import 'applications/applications_api.dart';
import 'clients/client_directory_api.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:zangar_beauty_api/zangar_beauty_api.dart' show BeautyControlApi;

import 'app.dart';
import 'beauty/beauty_domain.dart';
import 'beauty/isolated_send.dart';
import 'auth/web_session.dart';
import 'auth/navigation_stub.dart' if (dart.library.js_interop) 'auth/navigation_web.dart';
import 'auth/control_auth.dart';
import 'auth/keystore_store.dart';
import 'auth/web_auth_browser.dart';
import 'config.dart';
import 'shell/app_settings.dart';
import 'shell/navigator_store.dart';
import 'disputes/disputes_api.dart';
import 'flags/flags_api.dart';
import 'flags/platform_flags.dart';
import 'catalog/catalog_api.dart';
import 'home/home_api.dart';
import 'orders/orders_api.dart';
import 'account/account_security_api.dart';
import 'marketing/banners_api.dart';
import 'reviews/reviews_api.dart';
import 'partners/partners_api.dart';
import 'registry/shard_registry_api.dart';
import 'realtime/control_realtime.dart';
import 'support/support_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final diag = obs.Diagnostics(obs.Application.control)..install();
  final ControlAuth auth;
  final AppSettings settings;
  final AuthorizedSend send;
  final String baseUrl;
  AppLock? lock; // phones only: a browser has no biometric lock
  PushService? push; // Android only: the web console has no FCM registration
  MapsLauncher? maps; // web console: web maps only, nothing to remember
  RealtimeToken? realtimeToken; // web console: the BFF holds the token
  AuthorizedSend? registrySend; // phone only: a send that never ends the session
  BeautyControlApi? beauty; // null: this build has no Beauty direction
  FlagsApi? flags; // null: this build has no feature-flags service
  if (kIsWeb) {
    final web = ControlWebSession(Uri.base, (location) => navigate(location));
    auth = ControlAuth.web(web);
    settings = AppSettings();
    send = diag.instrument(web.send);
    baseUrl = Uri.base.origin;
    // The BFF answers 404 here when it has no Beauty upstream; the direction then stays hidden.
    beauty = BeautyControlApi(baseUrl: '$baseUrl/beauty', send: send);
    flags = FlagsApi(baseUrl: '$baseUrl/flags', send: send);
  } else {
    final store = KeystoreStore();
    final session = IdentitySession(config: AppConfig.identity(), store: store, browser: WebAuthBrowser());
    settings = AppSettings(store: store);
    session.language = () => appLanguage(settings.locale?.languageCode);
    maps = MapsLauncher(store: SecureNavigatorStore(store));
    await settings.load();
    late final PushService service;
    auth = ControlAuth(session: session, beforeSignOut: () => service.beforeSignOut());
    service = PushService(
      app: PushApp.control,
      enabled: true,
      transport: FirebaseTransport(onFirebaseReady: diag.restore),
      api: PushApi(baseUrl: AppConfig.homeServicesUrl, send: diag.instrument(session.send)),
      storage: const SecurePushStorage(),
      locale: () => appLanguage(settings.locale?.languageCode),
    );
    unawaited(service.start());
    settings.addListener(() => unawaited(service.languageChanged()));
    push = service;
    send = diag.instrument(session.send);
    realtimeToken = session.accessToken;
    baseUrl = AppConfig.homeServicesUrl;
    if (AppConfig.beautyUrl.isNotEmpty) {
      beauty = BeautyControlApi(baseUrl: AppConfig.beautyUrl, send: diag.instrument(isolatedSend(session.accessToken)));
    }
    if (AppConfig.flagsUrl.isNotEmpty) {
      registrySend = diag.instrument(isolatedSend(session.accessToken));
      flags = FlagsApi(baseUrl: AppConfig.flagsUrl, send: registrySend);
    }
    // Guards the stored session on this device only; Control's sign-in factors stay with Identity.
    lock = AppLock(session: session, store: store);
    await lock.start();
  }
  // On Android the registry is another service: its 401 must not sign the operator out (on web the BFF maps it).
  final registry = HttpShardRegistryApi(baseUrl: kIsWeb ? baseUrl : AppConfig.flagsUrl, send: registrySend ?? send);
  final api = HttpDisputesApi(baseUrl: baseUrl, send: send);
  final partners = HttpPartnersApi(baseUrl: baseUrl, send: send);
  final support = HttpSupportApi(baseUrl: baseUrl, send: send);
  final orders = HttpControlOrdersApi(baseUrl: baseUrl, send: send);
  final catalog = HttpCatalogApi(baseUrl: baseUrl, send: send);
  final applications = ApplicationsApi(baseUrl: baseUrl, send: send);
  final reviews = HttpReviewsApi(baseUrl: baseUrl, send: send);
  final banners = HttpBannersApi(baseUrl: baseUrl, send: send);
  final accountSecurity = HttpAccountSecurityApi(baseUrl: baseUrl, send: send);
  final access = ControlAccess(
    admin: HttpAdminApi(baseUrl: baseUrl, send: send),
    directory: HttpClientDirectoryApi(baseUrl: baseUrl, send: send),
  );
  runApp(
    ControlApp(
      domains: [
        if (beauty != null)
          BeautyDomain(beauty, cities: (lang) async => [for (final c in await catalog.cities(lang)) (c.slug, c.name)]),
      ],
      flags: flags == null ? null : PlatformFlags(flags),
      applications: applications,
      auth: auth,
      api: api,
      partners: partners,
      support: support,
      orders: orders,
      catalog: catalog,
      reviews: reviews,
      banners: banners,
      home: HttpHomeManagementApi(baseUrl: baseUrl, send: send),
      accountSecurity: accountSecurity,
      access: access,
      ordersPage: HttpOrdersPageApi(baseUrl: baseUrl, send: send),
      specialistRequests: HttpSpecialistRequestsApi(baseUrl: baseUrl, send: send),
      specialistProfile: HttpSpecialistProfileApi(baseUrl: baseUrl, send: send),
      reviewInsights: HttpReviewInsightsApi(baseUrl: baseUrl, send: send),
      registry: registry,
      trust: HttpTrustApi(baseUrl: baseUrl, send: send),
      restrictions: HttpRestrictionsApi(baseUrl: baseUrl, send: send),
      verification: HttpVerificationApi(baseUrl: baseUrl, send: send),
      settings: settings,
      push: push,
      maps: maps,
      lock: lock,
      realtime: controlRealtimeClient(serviceUrl: baseUrl, send: send, token: realtimeToken),
    ),
  );
  await lock?.whenUnlocked();
  await diag.measure(obs.Operation.auth, () => auth.bootstrap());
}
