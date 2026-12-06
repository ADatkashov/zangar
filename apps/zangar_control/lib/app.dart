import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'auth/control_auth.dart';
import 'disputes/disputes_api.dart';
import 'partners/partners_api.dart';
import 'ui/queue_screen.dart';
import 'ui/sign_in_screen.dart';

class ControlApp extends StatelessWidget {
  const ControlApp({super.key, required this.auth, required this.api, required this.partners});
  final ControlAuth auth;
  final DisputesApi api;
  final PartnersApi partners;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZANGAR Control',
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
          ControlAuthPhase.restoring => const Scaffold(body: Center(child: CircularProgressIndicator())),
          ControlAuthPhase.signedIn => QueueScreen(api: api, partners: partners, onSignOut: auth.signOut),
          _ => SignInScreen(auth: auth),
        },
      ),
    );
  }
}
