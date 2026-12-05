import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'auth/pro_auth.dart';
import 'jobs/jobs_api.dart';
import 'ui/jobs_screen.dart';
import 'ui/sign_in_screen.dart';

class ProApp extends StatelessWidget {
  const ProApp({super.key, required this.auth, required this.api});
  final ProAuth auth;
  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZANGAR Pro',
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: ThemeMode.system,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => switch (auth.phase) {
          ProAuthPhase.restoring => const Scaffold(body: Center(child: CircularProgressIndicator())),
          ProAuthPhase.signedIn => JobsScreen(api: api, onSignOut: auth.signOut),
          _ => SignInScreen(auth: auth),
        },
      ),
    );
  }
}
