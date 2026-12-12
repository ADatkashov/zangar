import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'auth/biz_auth.dart';
import 'onboarding/onboarding_api.dart';
import 'onboarding/onboarding_flow.dart';
import 'orders/orders_api.dart';
import 'services/services_api.dart';
import 'shell/app_settings.dart';
import 'shell/splash.dart';
import 'ui/home_shell.dart';
import 'ui/sign_in_screen.dart';

class BusinessApp extends StatefulWidget {
  const BusinessApp({super.key, required this.auth, required this.api, required this.services, this.settings, this.onboarding});
  final BizAuth auth;
  final OrdersApi api;
  final ServicesApi services;
  final OnboardingApi? onboarding;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  @override
  State<BusinessApp> createState() => _BusinessAppState();
}

class _BusinessAppState extends State<BusinessApp> {
  late final AppSettings _settings = widget.settings ?? AppSettings();

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    Widget cabinet(BuildContext _) => HomeShell(api: widget.api, services: widget.services, onSignOut: auth.signOut, settings: _settings, onboarding: widget.onboarding);
    final onboarding = widget.onboarding;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
      title: 'ZANGAR Business',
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
          BizAuthPhase.restoring => const SplashScreen(),
          BizAuthPhase.signedIn => onboarding == null
              ? cabinet(context)
              : OnboardingFlow(api: onboarding, onSignOut: auth.signOut, cabinet: cabinet),
          _ => SignInScreen(auth: auth, settings: _settings),
        },
      ),
      ),
    );
  }
}
