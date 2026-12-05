import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'auth/biz_auth.dart';
import 'orders/orders_api.dart';
import 'ui/home_shell.dart';
import 'ui/sign_in_screen.dart';

class BusinessApp extends StatelessWidget {
  const BusinessApp({super.key, required this.auth, required this.api});
  final BizAuth auth;
  final OrdersApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZANGAR Business',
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
          BizAuthPhase.restoring => const Scaffold(body: Center(child: CircularProgressIndicator())),
          BizAuthPhase.signedIn => HomeShell(api: api, onSignOut: auth.signOut),
          _ => SignInScreen(auth: auth),
        },
      ),
    );
  }
}
