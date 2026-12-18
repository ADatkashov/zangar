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
import 'ui/sign_in_screen.dart';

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

  // A tapped push only brings the console to the foreground: Control has no notification feed screen to open.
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
