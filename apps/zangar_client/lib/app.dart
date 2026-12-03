import 'package:material_ui/material_ui.dart';

import 'auth/auth_controller.dart';
import 'ui/home_screen.dart';
import 'ui/sign_in_screen.dart';

class ZangarApp extends StatelessWidget {
  const ZangarApp({super.key, required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZANGAR',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6B4F)), useMaterial3: true),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => switch (controller.phase) {
          SignInPhase.restoring => const Scaffold(body: Center(child: CircularProgressIndicator())),
          SignInPhase.signedIn => HomeScreen(controller: controller),
          _ => SignInScreen(controller: controller),
        },
      ),
    );
  }
}
