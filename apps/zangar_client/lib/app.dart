import 'package:material_ui/material_ui.dart';

import 'auth/auth_controller.dart';
import 'booking/repository.dart';
import 'booking/scope.dart';
import 'ui/home_shell.dart';
import 'ui/sign_in_screen.dart';
import 'ui/theme.dart';

class ZangarApp extends StatefulWidget {
  const ZangarApp({
    super.key,
    required this.controller,
    this.catalog = const NotConnectedBackend(),
    this.api = const NotConnectedBackend(),
    this.now = DateTime.now,
  });

  final AuthController controller;

  /// Booking contract. Defaults to [NotConnectedBackend]: no booking API exists yet, so the app says so instead of inventing data.
  final ServiceCatalog catalog;
  final BookingApi api;
  final DateTime Function() now;

  @override
  State<ZangarApp> createState() => _ZangarAppState();
}

class _ZangarAppState extends State<ZangarApp> {
  Locale? _override;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZANGAR',
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: ThemeMode.system,
      locale: _override,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) =>
          supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      builder: (context, child) => BookingScope(catalog: widget.catalog, api: widget.api, now: widget.now, child: child!),
      home: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => switch (widget.controller.phase) {
          SignInPhase.restoring => const Scaffold(body: Center(child: CircularProgressIndicator())),
          SignInPhase.signedIn => HomeShell(controller: widget.controller),
          _ => SignInScreen(controller: widget.controller, onLanguage: (c) => setState(() => _override = Locale(c))),
        },
      ),
    );
  }
}
