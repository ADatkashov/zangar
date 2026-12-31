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
import 'package:zangar_workspaces/zangar_workspaces.dart';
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
import 'ui/pro_navigation.dart' show ProBackTile;
import 'ui/job_chat_route.dart';
import 'ui/notifications_screen.dart';
import 'ui/sign_in_screen.dart';
import 'ui/pro_live_host.dart';

/// Design V2 colours of Pro over the shared tokens (same app-local pattern as Business): only this app is recoloured.
ZangarColors _proColors(ZHomeColors v, ZangarColors base, {required Color onPrimary}) => ZangarColors(
  background: v.page,
  card: v.card,
  ink: v.ink,
  muted: v.hint,
  outline: v.cardBorder,
  // Soft violet instead of the beige base tone (chips, tracks, placeholders).
  skeleton: v.accentSoft,
  primary: v.accent,
  onPrimary: onPrimary,
  primaryContainer: v.accentSoft,
  onPrimaryContainer: v.accent,
  danger: base.danger,
  onDanger: base.onDanger,
  pending: base.pending,
  confirmed: ZStatusColors(fg: v.accent, bg: v.accentSoft),
  success: base.success,
  neutral: ZStatusColors(fg: v.hint, bg: v.accentSoft),
);

ThemeData _proTheme(ThemeData base, ZangarColors z) => base.copyWith(
  scaffoldBackgroundColor: z.background,
  // Design V2 header: a left-aligned heavy title and the back button in a soft tile.
  appBarTheme: base.appBarTheme.copyWith(
    backgroundColor: z.background,
    centerTitle: false,
    titleSpacing: 12,
    titleTextStyle: TextStyle(fontFamily: 'Manrope', fontSize: 21, fontWeight: FontWeight.w800, color: z.ink),
  ),
  actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (_) => const ProBackTile()),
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

/// Light theme for ZANGAR Pro.
ThemeData proLightTheme() =>
    _proTheme(zangarLightTheme(), _proColors(ZHomeColors.light, ZangarColors.light, onPrimary: ZHomeColors.light.card));

/// Dark theme for ZANGAR Pro.
ThemeData proDarkTheme() =>
    _proTheme(zangarDarkTheme(), _proColors(ZHomeColors.dark, ZangarColors.dark, onPrimary: ZHomeColors.dark.page));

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
  VoidCallback? _cancelLoadWait;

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
      _cancelLoadWait?.call(); // a link of this account must not open for the next one
      // Signed out or expired: no pushed screen (job, form, notifications) may stay above the sign-in page.
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigator.currentState?.popUntil((r) => r.isFirst));
      unawaited(widget.chat?.clear()); // private messages never stay for the next account
      unawaited(_workspaces?.controller.reset());
      widget.beauty?.forget();
      unawaited(widget.push?.beforeSignOut()); // explicit sign-out already revoked; expiry still invalidates the FCM token
    }
    _phase = phase;
  }

  /// The bookings named by the push-opened feeds still in the stack.
  final _openFeeds = <String?>[];

  /// A tapped push carries ids only: open the notification feed; its cards open the job (resolved fresh from the server).
  void _openFromPush(PushMessage m) {
    if (m.domain == marketingPushDomain) return; // offers and news: opening the app is the whole action
    if (widget.auth.phase != ProAuthPhase.signedIn) {
      _pendingPush = m;
      return;
    }
    final nav = _navigator.currentState;
    if (nav == null) return;
    final beauty = widget.beauty;
    if (m.domain == 'beauty' && beauty != null) return _openBeauty(nav, beauty, m.targetId);
    // The inbox shortcut or link names no domain: show the feed of the workspace the specialist is in.
    final workspaces = _workspaces?.controller;
    if (m.eventId == 'link' && m.bookingId == null && beauty != null && workspaces != null) {
      if (workspaces.status == WorkspaceStatus.loading) return _openWhenLoaded(workspaces, m);
      if (workspaces.current.domain == WorkspaceDomain.beauty) return _openBeauty(nav, beauty, null);
    }
    final chat = widget.chat;
    final jobId = m.bookingId;
    if (m.action == orderMessageAction && jobId != null && chat != null) {
      unawaited(openJobChatFromPush(nav, chat: chat, api: widget.api, jobId: jobId, signedIn: () => widget.auth.phase == ProAuthPhase.signedIn));
      return;
    }
    // A feed already on top is replaced, so it is read again and the job a later push names still opens.
    // Buried under the job it opened, the same push (or the plain inbox link) stacks nothing.
    final onTop = _topRoute(nav) == 'notifications';
    final id = m.bookingId;
    if (!onTop && (_openFeeds.contains(id) || (id == null && _openFeeds.isNotEmpty))) return;
    final feed = MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'notifications'),
      builder: (_) => ProNotificationsScreen(load: widget.api.notifications, api: widget.api, markRead: widget.api.markNotificationsRead, openBookingId: m.bookingId),
    );
    _openFeeds.add(id);
    unawaited((onTop ? nav.pushReplacement(feed) : nav.push(feed)).whenComplete(() => _openFeeds.remove(id)));
  }

  static String? _topRoute(NavigatorState nav) {
    String? top;
    nav.popUntil((r) {
      top = r.settings.name;
      return true; // only looks at the top route, pops nothing
    });
    return top;
  }

  void _openWhenLoaded(WorkspaceController workspaces, PushMessage m) {
    _cancelLoadWait?.call(); // only the latest tap opens
    void listener() {
      if (workspaces.status == WorkspaceStatus.loading) return;
      _cancelLoadWait?.call();
      _openFromPush(m);
    }

    workspaces.addListener(listener);
    _cancelLoadWait = () {
      workspaces.removeListener(listener);
      _cancelLoadWait = null;
    };
  }

  /// A Beauty push names the visit; it is read fresh from the server. It opens above whatever is open, so a
  /// half-written form stays underneath.
  void _openBeauty(NavigatorState nav, BeautyWorkspace beauty, String? visit) {
    beauty.changes.bump();
    final name = 'beauty:${visit ?? 'feed'}';
    if (_topRoute(nav) == name) return; // already on screen
    unawaited(nav.push(MaterialPageRoute<void>(
      settings: RouteSettings(name: name),
      builder: (_) => visit == null
          ? BeautyNotificationsScreen(beauty: beauty)
          : BeautyAppointmentScreen(beauty: beauty, id: visit),
    )));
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
