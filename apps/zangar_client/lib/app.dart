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
import 'verticals/vertical_module.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'auth/auth_controller.dart';
import 'booking/repository.dart';
import 'home/master_screen.dart' show openMaster;
import 'home/home_api.dart';
import 'home/home_controller.dart';
import 'booking/scope.dart';
import 'checkout/address_map.dart';
import 'checkout/checkout_api.dart';
import 'checkout/location.dart';
import 'checkout/photo_io.dart';
import 'checkout/scope.dart';
import 'disputes/scope.dart';
import 'disputes/threads_api.dart';
import 'marketing/deep_links.dart';
import 'marketing/growth_api.dart';
import 'orders/order_chat_route.dart';
import 'orders/orders_api.dart';
import 'orders/order_history_screen.dart';
import 'orders/orders_controller.dart';
import 'orders/scope.dart';
import 'realtime/realtime_gate.dart';
import 'service_details/details_api.dart';
import 'shell/address_book.dart';
import 'shell/app_settings.dart';
import 'shell/home_shell.dart';
import 'shell/logged_out_screen.dart';
import 'shell/notification_center.dart';
import 'shell/notifications_screen.dart';
import 'shell/scope.dart';
import 'shell/splash_screen.dart';
import 'shell/support_center.dart';
import 'shell/user_profile.dart';
import 'shell/welcome_screen.dart';
import 'ui/client_theme.dart';
import 'ui/route_guard.dart';
import 'ui/sign_in_screen.dart';

class ZangarApp extends StatefulWidget {
  const ZangarApp({
    super.key,
    required this.controller,
    this.catalog = const NotConnectedBackend(),
    this.api = const NotConnectedBackend(),
    this.now = DateTime.now,
    this.settings,
    this.addresses,
    this.profile,
    this.support,
    this.notifications,
    this.push,
    this.verticals,
    this.home,
    this.details,
    this.checkout,
    this.orders,
    this.threads,
    this.ordersPoll,
    this.picker,
    this.uploader,
    this.location,
    this.mapBuilder,
    this.maps,
    this.passkeys,
    this.lock,
    this.realtime,
    this.chat,
    this.links,
  });

  final AuthController controller;

  /// Booking contract. Defaults to [NotConnectedBackend]: no booking API exists yet, so the app says so instead of inventing data.
  final ServiceCatalog catalog;
  final BookingApi api;
  final DateTime Function() now;

  /// Theme/language and local address book. Default: in-memory (tests); the real app passes keystore-backed ones.
  final AppSettings? settings;
  final AddressBook? addresses;
  final UserProfile? profile;
  final SupportCenter? support;
  final NotificationCenter? notifications;

  /// Firebase push (null in tests and in builds without Firebase options: the app keeps polling).
  final PushService? push;

  /// The directions of the super app this build ships besides Home Services.
  final VerticalRegistry? verticals;

  /// Home screen data. Defaults to [api] when it implements [HomeApi] (the real backend does), else the honest "not connected" state.
  final HomeApi? home;

  /// Service details data. Defaults to [api] when it implements [ServiceDetailsApi] (the real backend does).
  final ServiceDetailsApi? details;

  /// Checkout server side (photos, address search, drafts). Defaults to [api] when it implements [CheckoutApi] (the real backend does).
  final CheckoutApi? checkout;

  /// Orders list, history and review. Defaults to [api] when it implements [OrdersApi] (the real backend does).
  final OrdersApi? orders;

  /// Dispute/support threads. Defaults to [api] when it implements [ThreadsApi] (the real backend does).
  final ThreadsApi? threads;

  /// How often the orders screens refresh themselves (tests pass [Duration.zero] to switch polling off).
  final Duration? ordersPoll;

  /// Platform adapters of the checkout; tests replace them, the real app uses the system ones.
  final PhotoPicker? picker;
  final PhotoUploader? uploader;
  final LocationSource? location;
  final AddressMapBuilder? mapBuilder;

  /// External navigators. Default: no persistence (tests); the real app passes a keystore-backed one.
  final MapsLauncher? maps;

  /// Passkeys of the session. Default: the Identity SDK with the device's lock check; tests replace it.
  final Passkeys? passkeys;

  /// Biometric lock of the stored session (null on web and in tests: no lock).
  final AppLock? lock;

  /// Live updates (null in tests and builds without a service URL: screens refresh as before).
  final RealtimeClient? realtime;

  /// Order chat with the specialist (null in tests that do not use it: the order screen then has no chat entry).
  final ChatServices? chat;

  /// Marketing deep links. Defaults to the calls of [api] when it is the real backend.
  final DeepLinkApi? links;

  @override
  State<ZangarApp> createState() => _ZangarAppState();
}

class _ZangarAppState extends State<ZangarApp> with WidgetsBindingObserver {
  void Function()? _disposeLinks;
  void Function()? _disposeRecovery;
  final _navigator = GlobalKey<NavigatorState>();
  late final AppSettings _settings = widget.settings ?? AppSettings();
  late final AddressBook _addresses = widget.addresses ?? AddressBook();
  late final UserProfile _profile = widget.profile ?? UserProfile();
  late final SupportCenter _support = widget.support ?? SupportCenter();
  late final _verticals = orNoVerticals(widget.verticals);
  late final NotificationCenter _notifications = widget.notifications ?? NotificationCenter();
  late final HomeController _home = HomeController(
    widget.home ?? (widget.api is HomeApi ? widget.api as HomeApi : const NotConnectedBackend()),
    guestCities: _settings,
    guestRecent: _settings,
    offline: _settings.offlineCategories,
    isGuest: () => widget.controller.phase != SignInPhase.signedIn,
  );
  late final OrdersApi _ordersApi = widget.orders ?? (widget.api is OrdersApi ? widget.api as OrdersApi : const NotConnectedBackend());
  late final OrdersController _orders = OrdersController(_ordersApi, pollInterval: widget.ordersPoll ?? OrdersController.defaultPollInterval);
  late final PhotoPicker _picker = widget.picker ?? SystemPhotoPicker();
  late final MapsLauncher _maps = widget.maps ?? MapsLauncher();
  late final PhotoUploader _uploader = widget.uploader ?? HttpPhotoUploader();
  SignInPhase? _phase;
  bool _showLoggedOut = false;
  bool _showSignIn = false;
  bool _openReported = false;

  late final _deepLinks = DeepLinkOpener(
    api: widget.links ?? deepLinkApiFrom(widget.api),
    navigator: _navigator,
    verticals: _verticals,
    signedIn: () => widget.controller.phase == SignInPhase.signedIn,
    leaveRootScreens: () {
      if (_showLoggedOut) setState(() => _showLoggedOut = false);
    },
  );
  late final Passkeys _passkeys = widget.passkeys ?? SessionPasskeys(widget.controller.session);

  @override
  void initState() {
    super.initState();
    _disposeLinks = installDeviceLinks(
      role: 'client', host: verifiedLinkHost, lock: widget.lock, auth: widget.controller,
      signedIn: () => widget.controller.phase == SignInPhase.signedIn,
      signIn: () {
        if (widget.controller.phase != SignInPhase.restoring && !_showSignIn) {
          // The sign-in screen replaces the home route, so routes opened above it have to close first.
          _navigator.currentState?.popUntil((route) => route.isFirst);
          setState(() { _showLoggedOut = false; _showSignIn = true; });
        }
      },
      open: (uri) => _openFromPush(PushMessage(eventId: 'link', action: 'open', bookingId: destinationBooking(uri))),
      linkScheme: _deepLinks.scheme,
      linkHost: deepLinkHost,
      linkReady: () => widget.controller.phase != SignInPhase.restoring,
      openLink: (code) => unawaited(_deepLinks.open(code)),
    );
    _disposeRecovery = PhotoRecovery.attach(widget.lock, _navigator, KeystoreStore())?.dispose;
    WidgetsBinding.instance.addObserver(this);
    final push = widget.push;
    if (push != null) {
      push.onForeground = (m) {
        _notifications.load();
        _refreshVerticals();
        if (m.action == orderMessageAction) widget.chat?.poke();
      };
      push.suppressForeground = (m) => widget.chat?.suppresses(m.action, m.bookingId) ?? false;
      push.onOpen = (m) {
        // Only the direction code of the push; never its ids or text.
        final category = m.domain;
        reportMarketingEvent(growthApiFrom(widget.api), 'push_opened', dedupeKey: marketingEventKey('po'), props: {
          if (category != null && RegExp(r'^[a-z_]{1,32}$').hasMatch(category)) 'category': category,
        });
        _openFromPush(m);
      };
    }
    widget.controller.addListener(_onAuth);
    _onAuth();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.controller.phase == SignInPhase.signedIn) {
      unawaited(widget.push?.resume());
      _notifications.load();
      _refreshVerticals();
    }
  }

  /// Re-reads the signed-in client's data of the other directions (their badges, visits and favourites).
  void _refreshVerticals() => unawaited(_verticals.refresh(
        appLanguage(_settings.locale?.languageCode),
        signedIn: widget.controller.phase == SignInPhase.signedIn,
      ));

  /// A tapped push carries ids only: open the order it names (the server decides what the order screen shows), else the feed.
  void _openFromPush(PushMessage m) {
    _notifications.load();
    final nav = _navigator.currentState;
    if (nav == null || m.domain == marketingPushDomain) return; // offers and news: opening the app is the whole action
    if (_verticals.openPush(nav, m)) return _refreshVerticals();
    final id = m.bookingId;
    final chat = widget.chat;
    if (m.action == orderMessageAction && id != null && chat != null) {
      openOrderChatFromPush(nav, chat, id);
      return;
    }
    pushOnce(nav, id == null ? 'push:notifications' : 'push:order:$id', (_) => id == null ? const NotificationsScreen() : OrderHistoryScreen(orderId: id));
  }

  @override
  void didUpdateWidget(ZangarApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      // The harness (and any future controller swap) must not leave _onAuth listening to the old session.
      oldWidget.controller.removeListener(_onAuth);
      widget.controller.addListener(_onAuth);
      _phase = widget.controller.phase;
    }
  }

  @override
  void dispose() {
    _disposeLinks?.call();
    _disposeRecovery?.call();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onAuth);
    _orders.dispose();
    _verticals.dispose();
    super.dispose();
  }

  /// The account's addresses are loaded from the server as soon as the user is signed in (also on a new device).
  void _onAuth() {
    final phase = widget.controller.phase;
    // A real sign-out (signedIn -> signedOut) lands on the logged-out screen once, not straight on sign-in.
    if (phase != SignInPhase.signedIn && _phase == SignInPhase.signedIn && mounted) {
      setState(() => _showLoggedOut = true);
    }
    if (phase == SignInPhase.signedIn && _showLoggedOut && mounted) {
      setState(() => _showLoggedOut = false);
    }
    if (phase == SignInPhase.signedIn && _phase != SignInPhase.signedIn) {
      if ((_showLoggedOut || _showSignIn) && mounted) setState(() { _showLoggedOut = false; _showSignIn = false; });
      if (_phase != SignInPhase.restoring) _home.sessionStarted(); // a no-op before Home has loaded
      _addresses.sync();
      _profile.load();
      _notifications.load();
      _refreshVerticals();
      _reportAppOpen();
      _reportLogin();
      unawaited(widget.push?.signedIn());
      _deepLinks.signedInNow();
      // One offer at a time: the biometric lock first, then the passkey.
      unawaited(maybeOfferAppLock(widget.lock, _navigator).then((_) => maybeOfferPasskey(_passkeys, _navigator)));
    } else if (phase != SignInPhase.signedIn && _phase == SignInPhase.signedIn) {
      // Guest Mode starts here (sign-out or expiry): no personal data may survive into the guest shell.
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigator.currentState?.popUntil((r) => r.isFirst));
      _home.clear(); // the next account must never see this account's favourites
      _orders.clear(); // nor this account's orders
      _profile.clear();
      _notifications.clear();
      _verticals.signedOut();
      _support.clear();
      unawaited(widget.chat?.clear()); // private messages never stay for the next account
      unawaited(widget.push?.beforeSignOut()); // explicit logout already revoked; expiry still invalidates the FCM token
      unawaited(_addresses.clear());
      if (mounted) setState(() => _showLoggedOut = true);
    }
    _phase = phase;
  }

  /// Once per process, and only for a signed-in customer: the endpoint does not take guests.
  void _reportAppOpen() {
    if (_openReported) return;
    _openReported = true;
    reportMarketingEvent(growthApiFrom(widget.api), 'app_open', dedupeKey: 'open:${DateTime.now().microsecondsSinceEpoch}');
  }

  /// Only after the customer signed in just now: restoring a stored session is not a login.
  void _reportLogin() {
    final method = widget.controller.takeSignInMethod();
    if (method == null) return;
    reportMarketingEvent(growthApiFrom(widget.api), 'login_completed', dedupeKey: marketingEventKey('login'), props: {'method': method});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        initialRoute: widget.lock == null ? null : '/',
        navigatorKey: _navigator,
        title: 'ZANGAR',
        debugShowCheckedModeBanner: false,
        theme: clientTheme(Brightness.light),
        darkTheme: clientTheme(Brightness.dark),
        themeMode: _settings.themeMode,
        locale: _settings.locale,
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        localeListResolutionCallback: (preferred, supported) {
          for (final l in preferred ?? const <Locale>[]) {
            for (final s in supported) {
              if (s.languageCode == l.languageCode) return s;
            }
          }
          return const Locale('ru');
        },
        builder: (context, child) => ChatScope(services: widget.chat, child: RealtimeGate(client: widget.realtime, controller: widget.controller, notifications: _notifications, lock: widget.lock, child: AppLockGate(lock: widget.lock, navigator: _navigator, /* «Sign in another way»: a full sign-out, then the sign-in screen rather than the guest shell. */ signOut: () async {
          await widget.controller.logout();
          if (mounted) setState(() { _showLoggedOut = false; _showSignIn = true; });
        }, child: PasskeyScope(passkeys: _passkeys, child: MapsScope(
          launcher: _maps,
          child: ShellScope(
            openMaster: openMaster,
          settings: _settings,
          addresses: _addresses,
          profile: _profile,
          notifications: _notifications,
          support: _support,
          home: _home,
          auth: widget.controller,
          details: widget.details ?? (widget.api is ServiceDetailsApi ? widget.api as ServiceDetailsApi : const NotConnectedBackend()),
          child: BookingScope(
            catalog: widget.catalog,
            api: widget.api,
            now: widget.now,
            child: OrdersScope(
              api: _ordersApi,
              controller: _orders,
              detailPoll: widget.ordersPoll ?? OrderDetailController.defaultPollInterval,
              child: ThreadsScope(
                api: widget.threads ?? (widget.api is ThreadsApi ? widget.api as ThreadsApi : const NotConnectedBackend()),
                child: CheckoutScope(
              api: widget.checkout ?? (widget.api is CheckoutApi ? widget.api as CheckoutApi : const NotConnectedBackend()),
              picker: _picker,
              uploader: _uploader,
              location: widget.location ?? const SystemLocationSource(),
              mapBuilder: widget.mapBuilder ?? kundeAddressMap,
              child: _verticals.provide(ZIosAdaptations(child: child!)),
                ),
              ),
            ),
          ),
        ),
        ))))),
        home: ListenableBuilder(
          listenable: widget.controller,
          // Guest Mode: no session lands on the shell (public browsing); sign-in is asked for only by
          // protected actions (AuthGuard). A real sign-out first shows the logged-out screen once.
          builder: (context, _) => switch (widget.controller.phase) {
            SignInPhase.restoring => const SplashScreen(),
            SignInPhase.signedIn => HomeShell(controller: widget.controller),
            _ when _showLoggedOut => LoggedOutScreen(
                onSignIn: () => setState(() { _showLoggedOut = false; _showSignIn = true; }),
                onContinueAsGuest: () => setState(() => _showLoggedOut = false),
              ),
            // Sign-in opened from the logged-out screen is a root-level state, not a route: Back returns to the guest shell.
            _ when _showSignIn => SignInScreen(
                controller: widget.controller,
                onBack: () => setState(() => _showSignIn = false),
              ),
            _ when _settings.hasStore && !_settings.welcomeSeen => WelcomeScreen(
                onDone: () async {
                  await _settings.setWelcomeSeen();
                  if (mounted) setState(() {});
                },
                onSignIn: () async {
                  await _settings.setWelcomeSeen();
                  if (mounted) setState(() => _showSignIn = true);
                },
              ),
            _ => HomeShell(controller: widget.controller),
          },
        ),
      ),
    );
  }
}
