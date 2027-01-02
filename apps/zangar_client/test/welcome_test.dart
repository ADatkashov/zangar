import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/shell/app_settings.dart';
import 'package:zangar_client/shell/logged_out_screen.dart';
import 'package:zangar_client/shell/welcome_screen.dart';
import 'package:zangar_client/ui/theme.dart';

import 'package:zangar_identity/zangar_identity.dart' show InMemoryStore;

void main() {
  group('AppSettings welcome flag', () {
    test('welcomeSeen persists through the store and reloads', () async {
      final store = InMemoryStore();
      final a = AppSettings(store: store);
      await a.load();
      expect(a.hasStore, isTrue);
      expect(a.welcomeSeen, isFalse);
      await a.setWelcomeSeen();
      expect(a.welcomeSeen, isTrue);
      final b = AppSettings(store: store);
      await b.load();
      expect(b.welcomeSeen, isTrue);
    });

    test('without a store the welcome carousel stays out of the way', () async {
      final a = AppSettings();
      await a.load();
      expect(a.hasStore, isFalse);
      expect(a.welcomeSeen, isFalse);
    });
  });

  Future<void> pumpWelcome(WidgetTester t, {VoidCallback? onDone, VoidCallback? onSignIn}) async {
    t.view.physicalSize = const Size(400, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: WelcomeScreen(onDone: onDone ?? () {}, onSignIn: onSignIn ?? () {}),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('one screen: continue finishes, sign in opens sign-in', (t) async {
    var done = 0, signIn = 0;
    await pumpWelcome(t, onDone: () => done++, onSignIn: () => signIn++);
    expect(find.text('Заказывайте\nв несколько касаний'), findsOneWidget);
    expect(find.byKey(const Key('welcome-photo')), findsOneWidget);
    await t.tap(find.byKey(const Key('welcome-next')));
    expect((done, signIn), (1, 0));
    await t.tap(find.byKey(const Key('welcome-signin')));
    expect((done, signIn), (1, 1));
  });

  testWidgets('logged-out screen offers the way back to sign-in', (t) async {
    var tapped = false;
    t.view.physicalSize = const Size(400, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: LoggedOutScreen(onSignIn: () => tapped = true, onContinueAsGuest: () {}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('logged-out-title')), findsOneWidget);
    expect(find.text('До новых встреч!'), findsOneWidget);
    await t.tap(find.byKey(const Key('logged-out-signin')));
    await t.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('touch targets are at least 48 dp and the screen survives a small phone at 200% text', (t) async {
    for (final (size, scale) in [(const Size(400, 900), 1.0), (const Size(320, 568), 2.0)]) {
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
          child: MaterialApp(
            theme: zangarLightTheme(),
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: WelcomeScreen(onDone: () {}, onSignIn: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$size x$scale');
      if (scale == 1.0) {
        for (final k in ['welcome-next', 'welcome-signin']) {
          final r = t.getRect(find.byKey(Key(k)));
          expect(r.height, greaterThanOrEqualTo(47.9), reason: k);
          expect(r.width, greaterThanOrEqualTo(47.9), reason: k);
        }
      }
    }
  });
}
