import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/shell/logged_out_screen.dart';
import 'package:zangar_client/shell/welcome_screen.dart';

import 'security_test.dart' show FakeSecurityApi;

/// Flutter's built-in accessibility guidelines on screens that need no network fixtures:
/// 48dp tap targets, a label on every tappable node. (Contrast on the drawn art is judged
/// against the references in the visual audits, not here.)
Future<void> _pump(WidgetTester t, Widget screen, ThemeMode mode) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: clientTheme(Brightness.light),
    darkTheme: clientTheme(Brightness.dark),
    themeMode: mode,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: screen,
  ));
  await t.pumpAndSettle();
}

void main() {
  final screens = <String, Widget Function()>{
    'welcome': () => WelcomeScreen(onDone: () {}, langCode: 'ru', onLanguage: (_) {}),
    'logged out': () => LoggedOutScreen(onSignIn: () {}, onContinueAsGuest: () {}),
    'security': () => SecurityScreen(api: FakeSecurityApi()),
  };
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} (${mode.name}) meets tap target and label guidelines', (t) async {
        final handle = t.ensureSemantics();
        await _pump(t, e.value(), mode);
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }
}
