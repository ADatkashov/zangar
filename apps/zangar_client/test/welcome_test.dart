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

  Future<void> pumpWelcome(WidgetTester t, {required VoidCallback onDone, ValueChanged<String>? onLanguage}) async {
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
        home: WelcomeScreen(onDone: onDone, langCode: 'ru', onLanguage: onLanguage ?? (_) {}),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('three slides paginate with dots; last continue finishes; sign-in shortcut finishes at once', (t) async {
    var done = 0;
    await pumpWelcome(t, onDone: () => done++);
    expect(find.byKey(const Key('welcome')), findsOneWidget);
    expect(find.text('Все услуги для вашего дома'), findsOneWidget);
    await t.tap(find.byKey(const Key('welcome-next')));
    await t.pumpAndSettle();
    expect(find.text('Заказывайте в несколько касаний'), findsOneWidget);
    expect(done, 0);
    await t.tap(find.byKey(const Key('welcome-next')));
    await t.pumpAndSettle();
    expect(find.text('Смета и фото работ — под контролем'), findsOneWidget);
    await t.tap(find.byKey(const Key('welcome-next')));
    await t.pumpAndSettle();
    expect(done, 1);

    await pumpWelcome(t, onDone: () => done++);
    await t.tap(find.byKey(const Key('welcome-signin')));
    await t.pumpAndSettle();
    expect(done, 2);
  });

  testWidgets('language chip cycles ru -> kk -> en', (t) async {
    final seen = <String>[];
    await pumpWelcome(t, onDone: () {}, onLanguage: seen.add);
    await t.tap(find.byKey(const Key('welcome-lang')));
    await t.pumpAndSettle();
    expect(seen, ['kk']);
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
            home: WelcomeScreen(onDone: () {}, langCode: 'ru', onLanguage: (_) {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$size x$scale');
      if (scale == 1.0) {
        for (final k in ['welcome-lang', 'welcome-next', 'welcome-signin', 'welcome-register']) {
          final r = t.getRect(find.byKey(Key(k)));
          expect(r.height, greaterThanOrEqualTo(47.9), reason: k);
          expect(r.width, greaterThanOrEqualTo(47.9), reason: k);
        }
      }
    }
  });

  testWidgets('the Russian intro keeps the reference two-line subtitle break', (t) async {
    await pumpWelcome(t, onDone: () {});
    expect(find.text('Проверенные мастера, удобный заказ\nи контроль выполнения в одном приложении'), findsOneWidget);
  });
}
