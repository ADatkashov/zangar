import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/shell/splash.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  const taglines = {
    'ru': 'Развивайте свой бизнес вместе с ZANGAR',
    'kk': 'Бизнесіңізді ZANGAR-мен бірге дамытыңыз',
    'en': 'Grow your business with ZANGAR',
  };

  for (final entry in taglines.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('welcome renders in ${entry.key} with $mode', (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 540));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(entry.key),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: zangarLightTheme(),
            darkTheme: zangarDarkTheme(),
            themeMode: mode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: const SplashScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsOneWidget);
        for (final k in [
          'splash-mark',
          'splash-briefcase',
          'splash-tagline',
          'splash-waves',
        ]) {
          expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        }
        await tester.ensureVisible(find.text(entry.value));
        expect(find.text(entry.value).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
