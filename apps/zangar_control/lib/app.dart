import 'admin/access.dart';
import 'admin/access_scope.dart';
import 'applications/applications_api.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'auth/keystore_store.dart';
import 'verified_link_host.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'auth/control_auth.dart';
import 'disputes/disputes_api.dart';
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
import 'ui/company_card_screen.dart';
import 'ui/control_theme.dart';
import 'ui/order_party_links.dart';
import 'ui/specialist_open.dart';
import 'shell/app_settings.dart';
import 'shell/control_destination.dart';
import 'shell/control_domain.dart';
import 'orders/orders_page_api.dart';
import 'reviews/review_insights_api.dart';
import 'restrictions/restrictions_api.dart';
import 'security_trust/trust_api.dart';
import 'verification/verification_api.dart';
import 'shell/control_backends.dart';
import 'shell/control_shell.dart';
import 'specialists/specialist_profile_api.dart';
import 'specialists/specialist_requests_api.dart';
import 'shell/destination_router.dart';
import 'shell/destination_tracker.dart';
import 'shell/splash.dart';
import 'ui/sign_in_screen.dart';

class ControlApp extends StatefulWidget {
  const ControlApp({super.key, required this.auth, required this.api, required this.partners, required this.support, this.orders, this.catalog, this.settings, this.applications, this.reviews, this.banners, this.accountSecurity, this.access, this.push, this.ordersPage, this.specialistRequests, this.specialistProfile, this.reviewInsights, this.maps, this.home, this.lock, this.realtime, this.domains = const [], this.flags, this.registry, this.trust, this.restrictions, this.verification});
  final ControlAuth auth;
  final DisputesApi api;
  final PartnersApi partners;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final CatalogApi? catalog;
  final ApplicationsApi? applications;
  final ReviewsApi? reviews;
  final BannersApi? banners;
  final HomeManagementApi? home;

  /// Read-only shard registry (Database Infrastructure section).
  final ShardRegistryApi? registry;
  final AccountSecurityApi? accountSecurity;

  /// Biometric lock of the stored session (null on web and in tests: no lock).
  final AppLock? lock;

  /// Operator role/permissions (`GET /control/me`), loaded after sign-in; null in builds/tests without the admin API.
  final ControlAccess? access;

  /// Backends of the paged orders, specialists (requests, profile) and review insights screens; each is optional.
  final OrdersPageApi? ordersPage;
  final SpecialistRequestsApi? specialistRequests;
  final SpecialistProfileApi? specialistProfile;
  final ReviewInsightsApi? reviewInsights;

  /// Security & Trust endpoints; the section also needs the operator's SECURITY_READ.
  final TrustApi? trust;
  final RestrictionsApi? restrictions;
  final VerificationApi? verification;

  /// Firebase push for the Android build (null on web, in tests and in builds without Firebase options).
  final PushService? push;

  /// External navigation. Default: in-memory choice (web, tests); the Android build passes a keystore-backed one.
  final MapsLauncher? maps;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  /// Business directions besides Home Services; each loads after sign-in and forgets on sign-out.
  final List<ControlDomain> domains;

  /// Platform feature flags; loaded and forgotten with the session, like a direction.
  final PlatformFlags? flags;

  /// Live updates; null in tests: screens then refresh only on the operator's request.
  final RealtimeClient? realtime;

  @override
  State<ControlApp> createState() => _ControlAppState();
}

class _ControlAppState extends State<ControlApp> with WidgetsBindingObserver {
  late final AppSettings _settings = widget.settings ?? AppSettings();
  late final MapsLauncher _maps = widget.maps ?? MapsLauncher();
  ControlAuthPhase? _phase;

  @override
  void initState() {
    super.initState();
    _disposeLinks = installDeviceLinks(
      role: 'control', host: verifiedLinkHost, lock: widget.lock, auth: widget.auth,
      signedIn: () => widget.auth.phase == ControlAuthPhase.signedIn,
      open: (uri) => unawaited(openDestination(ControlDestination.fromUri(uri))),
    );
    _disposeRecovery = PhotoRecovery.attach(widget.lock, _navigator, KeystoreStore())?.dispose;
    WidgetsBinding.instance.addObserver(this);
    widget.auth.addListener(_onAuth);
    widget.push?.onOpen = _openFromPush;
    _onAuth();
  }

  @override
  void dispose() {
    _disposeLinks?.call();
    _disposeRecovery?.call();
    WidgetsBinding.instance.removeObserver(this);
    widget.auth.removeListener(_onAuth);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.auth.phase == ControlAuthPhase.signedIn) unawaited(widget.push?.resume());
  }

  void Function()? _disposeLinks;
  void Function()? _disposeRecovery;
  final _navigator = GlobalKey<NavigatorState>();

  late final _router = DestinationRouter(disputes: widget.api, support: widget.support, orders: widget.orders, applications: widget.applications);
  final _pending = PendingDestination();

  /// A tapped push carries ids only. The target is resolved fresh from the server (and so respects Control's own access);
  /// when it cannot be found the console stays where it is. While signed out the destination is remembered (in memory,
  /// kind + id only) and opened after the next sign-in.
  Future<void> _openFromPush(PushMessage m) => openDestination(ControlDestination.fromPush(m));

  final _tracker = DestinationTracker();

  /// An OS link (App Link / Universal Link / `zangar-control://open/...`) opens the same destinations as push, through the
  /// same path (server-resolved, deduplicated, remembered across sign-in). The URI is never logged. Always handled here:
  /// the app has no named routes, so letting the framework `pushNamed` an unknown link would throw; links that are not
  /// Control destinations (including the OIDC callback) are simply ignored.
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    final d = ControlDestination.fromLink(routeInformation.uri);
    if (d.kind != ControlDestinationKind.home) unawaited(openDestination(d));
    return true;
  }

  Future<void> openDestination(ControlDestination d) async {
    if (widget.auth.phase != ControlAuthPhase.signedIn) {
      _pending.remember(d);
      return;
    }
    final nav = _navigator.currentState;
    if (nav == null || await _tracker.reveal(nav, DestinationRouter.keyOf(d))) return;
    final route = await _router.resolve(d);
    if (route == null || !mounted || widget.auth.phase != ControlAuthPhase.signedIn) return;
    if (!await _tracker.reveal(nav, DestinationRouter.keyOf(d))) await nav.push(route);
  }

  void _onAuth() {
    final phase = widget.auth.phase;
    if (phase == ControlAuthPhase.signedIn && _phase != ControlAuthPhase.signedIn) {
      unawaited(widget.push?.signedIn());
      unawaited(widget.access?.load());
      for (final domain in widget.domains) {
        unawaited(domain.load());
      }
      unawaited(widget.flags?.load());
      unawaited(maybeOfferAppLock(widget.lock, _navigator));
      final pending = _pending.take();
      if (pending != null) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(openDestination(pending)));
    } else if (phase != ControlAuthPhase.signedIn && _phase == ControlAuthPhase.signedIn) {
      // Signed out, expired or revoked: no loaded screen or dialog may stay above the sign-in page.
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigator.currentState?.popUntil((r) => r.isFirst));
      unawaited(widget.push?.beforeSignOut()); // explicit sign-out already revoked; expiry still invalidates the FCM token
      widget.access?.reset();
      for (final domain in widget.domains) {
        domain.reset();
      }
      widget.flags?.reset();
    }
    _phase = phase;
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return ListenableBuilder(
      listenable: Listenable.merge([_settings, auth]),
      builder: (context, _) => MaterialApp(
      initialRoute: widget.lock == null ? null : '/',
        navigatorKey: _navigator,
      navigatorObservers: [_tracker],
      title: 'ZANGAR Control',
      debugShowCheckedModeBanner: false,
      theme: controlTheme(zangarLightTheme(bundledFonts: true)),
      darkTheme: controlTheme(zangarDarkTheme(bundledFonts: true)),
      themeMode: _settings.themeMode,
      builder: (context, child) {
        final access = widget.access;
        final app = ZIosAdaptations(child: child!);
        final scoped = MapsScope(launcher: _maps, child: access == null ? app : AccessScope(access: access, child: app));
        final live = ControlRealtimeHost(client: widget.realtime, auth: auth, access: access, child: scoped);
        return AppLockGate(lock: widget.lock, navigator: _navigator, signOut: auth.signOut, child: live);
      },
      locale: _settings.locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: ListenableBuilder(
        listenable: Listenable.merge([auth, ?widget.access]),
        builder: (context, _) => switch (auth.phase) {
          ControlAuthPhase.restoring => const SplashScreen(),
          ControlAuthPhase.signedIn => _partyLinks(ControlBackends(restrictions: widget.restrictions, trust: widget.trust, verification: widget.verification, ordersPage: widget.ordersPage, specialistRequests: widget.specialistRequests, specialistProfile: widget.specialistProfile, reviewInsights: widget.reviewInsights, catalog: widget.catalog, child: ControlShell(api: widget.api, partners: widget.partners, support: widget.support, orders: widget.orders, catalog: widget.catalog, applications: widget.applications, reviews: widget.reviews, banners: widget.banners, home: widget.home, registry: widget.registry, accountSecurity: widget.accountSecurity, access: widget.access, settings: _settings, onSignOut: auth.signOut, domains: widget.domains, flags: widget.flags))),
          _ => SignInScreen(auth: auth, onLanguage: _settings.setLanguage),
        },
      ),
      ),
    );
  }
}

/// The company and specialist rows of an order card open these screens.
Widget _partyLinks(Widget child) => OrderPartyLinks(
  company: (context, company, partners) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CompanyCardScreen(partner: company, partners: partners))),
  specialist: openSpecialistProfile,
  child: child,
);
