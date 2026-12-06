import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'auth/pro_auth.dart';
import 'jobs/jobs_api.dart';
import 'shell/app_settings.dart';
import 'shell/pro_shell.dart';
import 'shell/splash.dart';
import 'ui/sign_in_screen.dart';

class ProApp extends StatefulWidget {
  const ProApp({
    super.key,
    required this.auth,
    required this.api,
    this.settings,
  });
  final ProAuth auth;
  final JobsApi api;

  /// Theme/language. Default: in-memory (tests); the real app passes a keystore-backed one.
  final AppSettings? settings;

  @override
  State<ProApp> createState() => _ProAppState();
}

class _ProAppState extends State<ProApp> {
  late final AppSettings _settings = widget.settings ?? AppSettings();

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        title: 'ZANGAR Pro',
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(),
        darkTheme: zangarDarkTheme(),
        themeMode: _settings.themeMode,
        locale: _settings.locale,
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        localeResolutionCallback: (l, supported) => supported.firstWhere(
          (s) => s.languageCode == l?.languageCode,
          orElse: () => const Locale('ru'),
        ),
        home: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => switch (auth.phase) {
            ProAuthPhase.restoring => const SplashScreen(),
            ProAuthPhase.signedIn => ProShell(
              api: widget.api,
              settings: _settings,
              onSignOut: auth.signOut,
            ),
            _ => SignInScreen(auth: auth),
          },
        ),
      ),
    );
  }
}
