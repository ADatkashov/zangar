import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;

import 'package:material_ui/material_ui.dart';
import 'auth/keystore_store.dart';
import 'verified_link_host.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart' show IdentityApp;
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_realtime/zangar_realtime.dart' show RealtimeClient;
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'access/partner_access.dart';
import 'auth/biz_auth.dart';
import 'beauty/beauty_shell.dart';
import 'beauty/beauty_workspace.dart';
import 'onboarding/onboarding_api.dart';
import 'onboarding/onboarding_flow.dart';
import 'orders/orders_api.dart';
import 'realtime/business_realtime.dart';
import 'services/services_api.dart';
import 'shell/app_settings.dart';
import 'shell/splash.dart';
import 'ui/biz_chrome.dart';
import 'ui/biz_colors.dart';
import 'ui/employee_profile_route.dart';
import 'ui/home_shell.dart';
import 'ui/notifications_screen.dart';
import 'ui/orders_scope.dart';
import 'ui/sign_in_screen.dart';

/// Business accent from the owner's design references: violet `#7025EF` instead of the
/// shared design-system indigo primary. Only this app recolors - the shared tokens and
/// the other three apps keep their themes. Pairs are AA for text on their surfaces:
/// `#7025EF` on white is ~6.5:1; the dark primary is a light violet on the dark ground.
ZangarColors _businessColors(ZangarColors base, {Color? background, Color? card, required Color primary, required Color onPrimary, required Color primaryContainer, required Color onPrimaryContainer}) => ZangarColors(
      background: background ?? base.background,
      card: card ?? base.card,
      ink: base.ink,
      muted: base.muted,
      outline: base.outline,
      skeleton: base.skeleton,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      danger: base.danger,
      onDanger: base.onDanger,
      pending: base.pending,
      confirmed: ZStatusColors(fg: onPrimaryContainer == primary ? primary : onPrimaryContainer, bg: primaryContainer),
      success: base.success,
      neutral: base.neutral,
    );

ThemeData _businessTheme(ThemeData base, ZangarColors z) => base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: z.primary,
        onPrimary: z.onPrimary,
        primaryContainer: z.primaryContainer,
        onPrimaryContainer: z.onPrimaryContainer,
      ),
      extensions: [z],
      scaffoldBackgroundColor: z.background,
      // References: tall 52 px buttons, 18 px radius, 16 px semi-bold label.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: base.textTheme.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          foregroundColor: z.primary,
          side: BorderSide(color: z.primary, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: base.textTheme.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(ZSpace.minTarget, ZSpace.minTarget),
          foregroundColor: z.primary,
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ZSpace.radius),
          borderSide: BorderSide(color: z.primary, width: 2),
        ),
      ),
      navigationBarTheme: bizNavigationBarTheme(z),
    );

/// Light theme for ZANGAR Business: shared layout/typography, violet accent.
ThemeData businessLightTheme() => _businessTheme(
      zangarLightTheme(bundledFonts: true),
      _businessColors(
        ZangarColors.light,
        background: const Color(0xFFF8F7FC),
        card: const Color(0xFFFFFFFF),
        primary: BizColors.brand,
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFEFEDF9),
        onPrimaryContainer: BizColors.brand,
      ),
    );

/// Dark theme for ZANGAR Business: light violet primary on the shared dark ground.
ThemeData businessDarkTheme() => _businessTheme(
      zangarDarkTheme(bundledFonts: true),
      _businessColors(
        ZangarColors.dark,
        primary: BizColors.violetPale,
        onPrimary: const Color(0xFF2E1065),
        primaryContainer: const Color(0xFF4C1D95),
        onPrimaryContainer: BizColors.violetPale,
      ),
    );

class BusinessApp extends StatefulWidget {
  const BusinessApp({super.key, required this.auth, required this.api, required this.services, this.settings, this.onboarding, this.push, this.access, this.maps, this.passkeys, this.lock, this.realtime, this.beauty, this.links});
  final BizAuth auth;
  final OrdersApi api;
  final ServicesApi services;
  final OnboardingApi? onboarding;

  /// Marketing deep links (partner sign-up); null in tests that do not use them.
  final DeepLinkApi? links;

  /// The Beauty workspace; null without a Beauty URL, and then the app is the Home Services app only.
  final BeautyWorkspace? beauty;

  /// Reads `GET /partner/access` after sign-in so screens hide actions the role lacks (null in tests: everything stays visible).
  final PartnerAccessApi? access;

  /// External navigators. Default: the OS launcher remembering the choice in the settings store; tests inject a fake.
  final MapsLauncher? maps;

  /// Firebase push (null in tests and in builds without Firebase options: the app keeps polling).
  final PushService? push;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  /// Biometric lock of the stored session (null on web and in tests: no lock).
  final AppLock? lock;

  /// Live updates (null in tests: screens refresh manually and by their timers).
  final RealtimeClient? realtime;

  /// Passkeys of the session. Default: the Identity SDK with the device's lock check; tests replace it.
  final Passkeys? passkeys;

  @override
  State<BusinessApp> createState() => _BusinessAppState();
}

class _BusinessAppState extends State<BusinessApp> with WidgetsBindingObserver {
  late final AppSettings _settings = widget.settings ?? AppSettings();
  late final MapsLauncher _maps = widget.maps ?? MapsLauncher(store: _settings.navigatorStore);
  void Function()? _disposeLinks;
  void Function()? _disposeRecovery;
  final _navigator = GlobalKey<NavigatorState>();
  BizAuthPhase? _phase;
  WorkspaceController? _workspaces;
  PartnerPermissions _permissions = PartnerPermissions.open;

  late final Passkeys _passkeys = widget.passkeys ?? SessionPasskeys(widget.auth.session);

  @override
  void initState() {
    super.initState();
    _disposeLinks = installDeviceLinks(
      role: 'business', host: verifiedLinkHost, lock: widget.lock, auth: widget.auth,
      signedIn: () => widget.auth.phase == BizAuthPhase.signedIn,
      open: (uri) => _openFromPush(PushMessage(eventId: 'link', action: 'open', bookingId: destinationBooking(uri))),
      linkScheme: IdentityApp.business.redirectScheme,
      linkReady: () => widget.auth.phase != BizAuthPhase.restoring,
      openLink: (code) => unawaited(_openDeepLink(code)),
    );
    _disposeRecovery = PhotoRecovery.attach(widget.lock, _navigator, KeystoreStore())?.dispose;
    WidgetsBinding.instance.addObserver(this);
    widget.push?.onOpen = _openFromPush;
    widget.auth.addListener(_onAuth);
    _onAuth();
  }

  /// Partner sign-up links only. Whoever is not a partner yet already lands on sign-in or registration, so there is nothing to
  /// navigate to: the open is counted and nothing else happens. Other targets belong to the client app and are ignored.
  Future<void> _openDeepLink(String code) async {
    final links = widget.links;
    final link = await links?.resolve(code);
    if (link == null || link.target != 'partner_signup') return;
    final platform = switch (defaultTargetPlatform) { TargetPlatform.android => 'android', TargetPlatform.iOS => 'ios', _ => null };
    if (platform != null) await links!.reportOpen(link.code, platform);
  }

  @override
  void dispose() {
    _disposeLinks?.call();
    _disposeRecovery?.call();
    WidgetsBinding.instance.removeObserver(this);
    widget.auth.removeListener(_onAuth);
    _workspaces?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || widget.auth.phase != BizAuthPhase.signedIn) return;
    unawaited(widget.push?.resume());
    unawaited(widget.beauty?.push?.resume());
  }

  void _onAuth() {
    final phase = widget.auth.phase;
    if (phase == BizAuthPhase.signedIn && _phase != BizAuthPhase.signedIn) {
      unawaited(widget.push?.signedIn());
      unawaited(widget.beauty?.push?.signedIn());
      // One offer at a time: the biometric lock first, then the passkey.
      unawaited(maybeOfferAppLock(widget.lock, _navigator).then((_) => maybeOfferPasskey(_passkeys, _navigator)));
      unawaited(_loadAccess());
      _replayPendingPush();
    } else if (phase != BizAuthPhase.signedIn && _phase == BizAuthPhase.signedIn) {
      // Signed out or expired: no pushed screen or dialog may stay above the sign-in page.
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigator.currentState?.popUntil((r) => r.isFirst));
      unawaited(widget.beauty?.push?.beforeSignOut());
      unawaited(widget.push?.beforeSignOut()); // explicit sign-out already revoked; expiry still invalidates the FCM token
      widget.beauty?.opening.value = null;
      _permissions = PartnerPermissions.open;
      unawaited(_workspaces?.reset());
    }
    _phase = phase;
  }

  /// With a Beauty URL the signed-in home is one of the two domains; without one it stays [homeServices] alone.
  Widget _signedIn(WidgetBuilder homeServices) {
    final beauty = widget.beauty;
    if (beauty == null) return Builder(builder: homeServices);
    final controller = _workspaces ??= WorkspaceController(store: beauty.store, modules: [
      WorkspaceModule(domain: WorkspaceDomain.homeServices, probe: beauty.homeServicesProbe, builder: homeServices),
      WorkspaceModule(
        domain: WorkspaceDomain.beauty,
        probe: beauty.probe,
        builder: (_) => BeautyShell(
            api: beauty.api, settings: _settings, onSignOut: widget.auth.signOut, push: beauty.push, opening: beauty.opening),
      ),
    ]);
    return WorkspaceHost(controller: controller, onSignOut: widget.auth.signOut, loading: (_) => const SplashScreen());
  }

  Future<void> _loadAccess() async {
    final p = await widget.access?.load();
    if (mounted && p != null) setState(() => _permissions = p);
  }

  PushMessage? _pendingPush;

  /// A tapped push carries ids only: open the feed and, when the push names an order, that order (resolved fresh from the server).
  /// Not signed in yet (cold start, expired session): the tap is kept and replayed once the cabinet is up, so sign-in returns to the
  /// original action. Repeated taps never stack screens: the stack is reset to the shell first, so Back lands on Home.
  void _openFromPush(PushMessage m) {
    if (m.domain == marketingPushDomain) return; // offers and news: opening the app is the whole action
    if (widget.auth.phase != BizAuthPhase.signedIn) {
      _pendingPush = m;
      return;
    }
    final nav = _navigator.currentState;
    if (nav == null) return;
    nav.popUntil((r) => r.isFirst);
    if (widget.beauty?.claim(m) ?? false) {
      unawaited(_workspaces?.open(WorkspaceDomain.beauty));
      return;
    }
    nav.push(MaterialPageRoute<void>(builder: (_) => NotificationsScreen(api: widget.api, openBookingId: m.bookingId)));
  }

  void _replayPendingPush() {
    final m = _pendingPush;
    if (m == null) return;
    _pendingPush = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFromPush(m));
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    Widget cabinet(BuildContext _) => HomeShell(api: widget.api, services: widget.services, onSignOut: auth.signOut, settings: _settings, onboarding: widget.onboarding, autoRefreshInterval: const Duration(seconds: 45));
    final onboarding = widget.onboarding;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
      initialRoute: widget.lock == null ? null : '/',
        navigatorKey: _navigator,
      title: 'ZANGAR Business',
      debugShowCheckedModeBanner: false,
      theme: businessLightTheme(),
      darkTheme: businessDarkTheme(),
      themeMode: _settings.themeMode,
      builder: (context, child) => BusinessRealtime(client: widget.realtime, auth: auth, onMembership: () async {
        unawaited(_workspaces?.refresh());
        await _loadAccess();
      }, child: AppLockGate(lock: widget.lock, navigator: _navigator, signOut: auth.signOut, child: PasskeyScope(passkeys: _passkeys, child: MapsScope(launcher: _maps, child: PartnerAccessScope(permissions: _permissions, child: OrdersScope(api: widget.api, child: withEmployeeProfile(ZIosAdaptations(child: child ?? const SizedBox.shrink())))))))),
      locale: _settings.locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => switch (auth.phase) {
          BizAuthPhase.restoring => const SplashScreen(),
          BizAuthPhase.signedIn => _signedIn((context) => onboarding == null
              ? cabinet(context)
              : OnboardingFlow(api: onboarding, onSignOut: auth.signOut, cabinet: cabinet)),
          _ => SignInScreen(auth: auth, settings: _settings),
        },
      ),
      ),
    );
  }
}
