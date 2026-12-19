import 'applications/applications_api.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import 'auth/control_auth.dart';
import 'disputes/disputes_api.dart';
import 'catalog/catalog_api.dart';
import 'orders/orders_api.dart';
import 'account/account_security_api.dart';
import 'marketing/banners_api.dart';
import 'reviews/reviews_api.dart';
import 'partners/partners_api.dart';
import 'support/support_api.dart';
import 'shell/app_settings.dart';
import 'shell/control_shell.dart';
import 'shell/splash.dart';
import 'ui/dispute_screen.dart';
import 'ui/orders_screen.dart';
import 'ui/sign_in_screen.dart';
import 'ui/support_queue_screen.dart';
import 'applications/applications_screen.dart';

class ControlApp extends StatefulWidget {
  const ControlApp({super.key, required this.auth, required this.api, required this.partners, required this.support, this.orders, this.catalog, this.settings, this.applications, this.reviews, this.banners, this.accountSecurity, this.push});
  final ControlAuth auth;
  final DisputesApi api;
  final PartnersApi partners;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final CatalogApi? catalog;
  final ApplicationsApi? applications;
  final ReviewsApi? reviews;
  final BannersApi? banners;
  final AccountSecurityApi? accountSecurity;

  /// Firebase push for the Android build (null on web, in tests and in builds without Firebase options).
  final PushService? push;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  @override
  State<ControlApp> createState() => _ControlAppState();
}

class _ControlAppState extends State<ControlApp> with WidgetsBindingObserver {
  late final AppSettings _settings = widget.settings ?? AppSettings();
  ControlAuthPhase? _phase;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.auth.addListener(_onAuth);
    widget.push?.onOpen = _openFromPush;
    _onAuth();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.auth.removeListener(_onAuth);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.auth.phase == ControlAuthPhase.signedIn) unawaited(widget.push?.resume());
  }

  final _navigator = GlobalKey<NavigatorState>();

  /// A tapped push carries ids only. The target is resolved fresh from the server (and so respects Control's own access);
  /// when it cannot be found the console simply stays where it is.
  Future<void> _openFromPush(PushMessage m) async {
    final nav = _navigator.currentState;
    if (nav == null) return;
    try {
      switch (m.action) {
        case 'dispute_opened' || 'dispute_message' || 'sla_dispute':
          final disputes = await widget.api.list();
          final d = disputes.where((x) => (m.targetId != null && x.id == m.targetId) || (m.bookingId != null && x.bookingId == m.bookingId)).firstOrNull;
          if (d != null) await nav.push(MaterialPageRoute<void>(builder: (_) => DisputeScreen(dispute: d, api: widget.api)));
        case 'problem_reported' || 'sla_unassigned':
          final orders = widget.orders;
          final id = m.bookingId;
          if (orders == null || id == null) return;
          final o = (await orders.list()).where((x) => x.id == id).firstOrNull;
          if (o != null) await nav.push(MaterialPageRoute<void>(builder: (_) => OrderDetailScreen(order: o, api: orders)));
        case 'application_submitted':
          final apps = widget.applications;
          final id = m.targetId;
          if (apps != null && id != null) {
            await nav.push(MaterialPageRoute<void>(builder: (_) => ApplicationDetailsScreen(api: apps, id: id)));
          }
        case 'support_message':
          await nav.push(MaterialPageRoute<void>(builder: (_) => SupportQueueScreen(api: widget.support)));
      }
    } on Object {
      // Offline or not found: stay on the current screen.
    }
  }

  void _onAuth() {
    final phase = widget.auth.phase;
    if (phase == ControlAuthPhase.signedIn && _phase != ControlAuthPhase.signedIn) {
      unawaited(widget.push?.signedIn());
    } else if (phase != ControlAuthPhase.signedIn && _phase == ControlAuthPhase.signedIn) {
      unawaited(widget.push?.beforeSignOut()); // explicit sign-out already revoked; expiry still invalidates the FCM token
    }
    _phase = phase;
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
      navigatorKey: _navigator,
      title: 'ZANGAR Control',
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: _settings.themeMode,
      locale: _settings.locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => switch (auth.phase) {
          ControlAuthPhase.restoring => const SplashScreen(),
          ControlAuthPhase.signedIn => ControlShell(api: widget.api, partners: widget.partners, support: widget.support, orders: widget.orders, catalog: widget.catalog, applications: widget.applications, reviews: widget.reviews, banners: widget.banners, accountSecurity: widget.accountSecurity, settings: _settings, onSignOut: auth.signOut),
          _ => SignInScreen(auth: auth, onLanguage: _settings.setLanguage),
        },
      ),
      ),
    );
  }
}
