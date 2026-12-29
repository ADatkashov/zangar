import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'auth/keystore_store.dart';
import 'verified_link_host.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'auth/pro_auth.dart';
import 'beauty/appointment_screen.dart';
import 'beauty/notifications_screen.dart';
import 'beauty/shell.dart';
import 'beauty/workspaces.dart';
import 'jobs/jobs_api.dart';
import 'location/location_sharing.dart';
import 'shell/app_settings.dart';
import 'shell/navigator_store.dart';
import 'shell/pro_shell.dart';
import 'shell/splash.dart';
import 'ui/job_chat_route.dart';
import 'ui/notifications_screen.dart';
import 'ui/sign_in_screen.dart';
import 'ui/pro_live_host.dart';
import 'ui/pro_palette.dart';

/// Pro accent from the owner's design references: emerald `#047857` instead of the shared
/// design-system indigo primary (same app-local pattern as Business). Only this app recolors;
/// shared tokens and the other apps keep their themes. Pairs are AA: `#047857` on white is
/// ~5.2:1; the dark primary is a light emerald on the dark ground.
ZangarColors _proColors(
  ZangarColors base, {
  required Color primary,
  required Color onPrimary,
  required Color primaryContainer,
  required Color onPrimaryContainer,
  Color? background,
}) => ZangarColors(
  background: background ?? base.background,
  card: base.card,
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
  confirmed: ZStatusColors(
    fg: onPrimaryContainer == primary ? primary : onPrimaryContainer,
    bg: primaryContainer,
  ),
  success: base.success,
  neutral: base.neutral,
);

ThemeData _proTheme(ThemeData base, ZangarColors z) => base.copyWith(
  scaffoldBackgroundColor: z.background,
  appBarTheme: base.appBarTheme.copyWith(backgroundColor: z.background),
  colorScheme: base.colorScheme.copyWith(
    primary: z.primary,
    onPrimary: z.onPrimary,
    primaryContainer: z.primaryContainer,
    onPrimaryContainer: z.onPrimaryContainer,
    secondary: z.primary,
    secondaryContainer: z.primaryContainer,
    onSecondaryContainer: z.onPrimaryContainer,
  ),
  extensions: [z],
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
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: z.card,
    indicatorColor: z.primaryContainer,
    height: 68,
  ),
);

/// Light theme for ZANGAR Pro: shared layout/typography, emerald accent (#047857 on #FAF7F2 ground).
ThemeData proLightTheme() => _proTheme(
  zangarLightTheme(),
  _proColors(
    ZangarColors.light,
    primary: ProPalette.emerald,
    onPrimary: const Color(0xFFFFFFFF),
    primaryContainer: const Color(0xFFD1FAE5),
    onPrimaryContainer: ProPalette.emeraldDeep,
    // warm pink-cream ground sampled from the references (#FDF5F2 / #FEF5F0)
    background: const Color(0xFFFDF6F2),
  ),
);

/// Dark theme for ZANGAR Pro: light emerald primary on the shared dark ground.
ThemeData proDarkTheme() => _proTheme(
  zangarDarkTheme(),
  _proColors(
    ZangarColors.dark,
    primary: ProPalette.emeraldMint,
    onPrimary: const Color(0xFF022C22),
    primaryContainer: const Color(0xFF064E3B),
    onPrimaryContainer: const Color(0xFFA7F3D0),
  ),
);

class ProApp extends StatefulWidget {
  const ProApp({
    super.key,
    required this.auth,
    required this.api,
    this.settings,
    this.push,
    this.maps,
    this.passkeys,
    this.lock,
    this.realtime,
    this.sharing,
    this.chat,
    this.beauty,
  });

  /// The Beauty domain; null in builds without its URL (the app is then exactly the Home Services app).
  final BeautyWorkspace? beauty;

  /// Order chat with the client (null in tests that do not use it: the job screen then has no chat entry).
  final ChatServices? chat;

  /// Live updates and opt-in location sharing; null in tests: screens reload as before.
  final RealtimeClient? realtime;
  final LocationSharing? sharing;

  /// Biometric lock of the stored session (null on web and in tests: no lock).
  final AppLock? lock;
  final ProAuth auth;
  final JobsApi api;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  /// Firebase push (null in tests and in builds without Firebase options: the app keeps polling).
  final PushService? push;


  /// External navigation. Default: the installed navigators, remembered in the settings store.
  final MapsLauncher? maps;

  /// Passkeys of the session. Default: the Identity SDK with the device's lock check; tests replace it.
  final Passkeys? passkeys;

  @override
  State<ProApp> createState() => _ProAppState();
}

class _ProAppState extends State<ProApp> with WidgetsBindingObserver {
  late final AppSettings _settings = widget.settings ?? AppSettings();
  late final MapsLauncher _maps = widget.maps ??
      MapsLauncher(store: switch (_settings.store) { final store? => SecureNavigatorStore(store), null => null });
  void Function()? _disposeLinks;
  void Function()? _disposeRecovery;
  final _navigator = GlobalKey<NavigatorState>();
  ProAuthPhase? _phase;
  ProWorkspaces? _workspaces;

  /// A tapped push that arrived while signed out is opened right after sign-in (the original action).
  PushMessage? _pendingPush;
  bool _notificationsOpen = false;

  late final Passkeys _passkeys = widget.passkeys ?? SessionPasskeys(widget.auth.session);

  @override
  void initState() {
    super.initState();
    _disposeLinks = installDeviceLinks(
      role: 'pro', host: verifiedLinkHost, lock: widget.lock, auth: widget.auth,
      signedIn: () => widget.auth.phase == ProAuthPhase.signedIn,
      open: (uri) => _openFromPush(PushMessage(eventId: 'link', action: 'open', bookingId: destinationBooking(uri))),
    );
    _disposeRecovery = PhotoRecovery.attach(widget.lock, _navigator, KeystoreStore())?.dispose;
    WidgetsBinding.instance.addObserver(this);
    widget.push
      ?..onOpen = _openFromPush
      ..onForeground = (m) {
        if (m.domain == 'beauty') widget.beauty?.changes.bump();
        if (m.action == orderMessageAction) widget.chat?.poke();
      }
      ..suppressForeground = (m) => widget.chat?.suppresses(m.action, m.bookingId) ?? false;
    widget.auth.addListener(_onAuth);
    _onAuth();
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
    if (state == AppLifecycleState.resumed && widget.auth.phase == ProAuthPhase.signedIn) unawaited(widget.push?.resume());
  }

  void _onAuth() {
    final phase = widget.auth.phase;
    if (phase == ProAuthPhase.signedIn && _phase != ProAuthPhase.signedIn) {
      unawaited(widget.push?.signedIn());
      // One offer at a time: the biometric lock first, then the passkey.
      unawaited(maybeOfferAppLock(widget.lock, _navigator).then((_) => maybeOfferPasskey(_passkeys, _navigator)));
      final pending = _pendingPush;
      if (pending != null) {
        _pendingPush = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => _openFromPush(pending));
      }
    } else if (phase != ProAuthPhase.signedIn && _phase == ProAuthPhase.signedIn) {
      // Signed out or expired: no pushed screen (job, form, notifications) may stay above the sign-in page.
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigator.currentState?.popUntil((r) => r.isFirst));
      unawaited(widget.chat?.clear()); // private messages never stay for the next account
      unawaited(_workspaces?.controller.reset());
      widget.beauty?.forget();
      unawaited(widget.push?.beforeSignOut()); // explicit sign-out already revoked; expiry still invalidates the FCM token
    }
    _phase = phase;
  }

  /// A tapped push carries ids only: open the notification feed; its cards open the job (resolved fresh from the server).
  void _openFromPush(PushMessage m) {
    if (widget.auth.phase != ProAuthPhase.signedIn) {
      _pendingPush = m;
      return;
    }
    final nav = _navigator.currentState;
    if (nav == null) return;
    final beauty = widget.beauty;
    if (m.domain == 'beauty' && beauty != null) return _openBeauty(nav, beauty, m.targetId);
    final chat = widget.chat;
    final jobId = m.bookingId;
    if (m.action == orderMessageAction && jobId != null && chat != null) {
      unawaited(openJobChatFromPush(nav, chat: chat, api: widget.api, jobId: jobId, signedIn: () => widget.auth.phase == ProAuthPhase.signedIn));
      return;
    }
    if (_notificationsOpen) return; // already showing the feed: no duplicate screen
    _notificationsOpen = true;
    nav
        .push(MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'notifications'),
          builder: (_) => ProNotificationsScreen(load: widget.api.notifications, api: widget.api, markRead: widget.api.markNotificationsRead, openBookingId: m.bookingId),
        ))
        .whenComplete(() => _notificationsOpen = false);
  }

  /// A Beauty push names the visit; it is read fresh from the server.
  void _openBeauty(NavigatorState nav, BeautyWorkspace beauty, String? visit) {
    nav.popUntil((r) => r.isFirst);
    unawaited(nav.push(MaterialPageRoute<void>(
      builder: (_) => visit == null
          ? BeautyNotificationsScreen(beauty: beauty)
          : BeautyAppointmentScreen(beauty: beauty, id: visit),
    )));
    beauty.changes.bump();
  }

  Widget _homeServices() => ProShell(
        api: widget.api,
        settings: _settings,
        onSignOut: widget.auth.signOut,
        autoRefreshInterval: const Duration(seconds: 45),
      );

  /// With Beauty the signed-in home is one of the two domains; without it the Home Services shell alone.
  Widget _signedIn() {
    final beauty = widget.beauty;
    if (beauty == null) return _homeServices();
    final workspaces = _workspaces ??= ProWorkspaces(
      beauty: beauty,
      home: _homeServices,
      beautyShell: (_) => BeautyProShell(
        beauty: beauty,
        settings: _settings,
        onSignOut: widget.auth.signOut,
        autoRefreshInterval: const Duration(seconds: 45),
      ),
    );
    return workspaces.build(widget.auth.signOut);
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        initialRoute: widget.lock == null ? null : '/',
        navigatorKey: _navigator,
        title: 'ZANGAR Pro',
        debugShowCheckedModeBanner: false,
        theme: proLightTheme(),
        darkTheme: proDarkTheme(),
        themeMode: _settings.themeMode,
        locale: _settings.locale,
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        localeResolutionCallback: (l, supported) => supported.firstWhere(
          (s) => s.languageCode == l?.languageCode,
          orElse: () => const Locale('ru'),
        ),
        builder: (context, child) => ChatScope(services: widget.chat, child: AppLockGate(lock: widget.lock, navigator: _navigator, signOut: widget.auth.signOut, child: PasskeyScope(passkeys: _passkeys, child: MapsScope(launcher: _maps, child: ZIosAdaptations(child: ProLiveHost(auth: widget.auth, realtime: widget.realtime, sharing: widget.sharing, child: child!)))))),
        home: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => switch (auth.phase) {
            ProAuthPhase.restoring => const SplashScreen(),
            ProAuthPhase.signedIn => _signedIn(),
            _ => SignInScreen(auth: auth, settings: _settings),
          },
        ),
      ),
    );
  }
}
