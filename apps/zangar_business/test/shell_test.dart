import 'package:flutter_test/flutter_test.dart';
import 'service_fixtures.dart' show FakeServices;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'order_fixtures.dart' show FakeApi;

class _Host extends StatelessWidget {
  const _Host({required this.api, required this.settings, required this.onSignOut});
  final FakeApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: settings.themeMode,
          locale: settings.locale,
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: HomeShell(api: api, services: FakeServices(), settings: settings, onSignOut: onSignOut),
        ),
      );
}

Future<void> shell(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1, Brightness brightness = Brightness.light, VoidCallback? onSignOut}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(_Host(api: FakeApi([]), settings: AppSettings(), onSignOut: onSignOut ?? () {}));
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('three tabs: queue, team, profile; sign-out lives only in the profile', (t) async {
    var out = 0;
    await shell(t, onSignOut: () => out++);
    for (final k in ['tab-queue', 'tab-team', 'tab-profile']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    await tab(t, 'tab-team');
    expect(find.byKey(const Key('sign-out')), findsNothing);
    await tab(t, 'tab-profile');
    await t.scrollUntilVisible(find.byKey(const Key('open-support')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.tap(find.byKey(const Key('open-support')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('support-body')), findsOneWidget);
    await t.tap(find.text('Закрыть'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('sign-out')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sign-out')));
    expect(out, 1);
  });

  testWidgets('profile: theme and language apply immediately', (t) async {
    await shell(t);
    await tab(t, 'tab-profile');
    await t.tap(find.byKey(const Key('theme-dark')));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.byKey(const Key('profile')))).brightness, Brightness.dark);
    await t.scrollUntilVisible(find.byKey(const Key('set-lang-en')), 200, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('set-lang-en')));
    await t.pumpAndSettle();
    expect(find.text('Company account'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('set-lang-kk')), 200, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('set-lang-kk')));
    await t.pumpAndSettle();
    expect(find.text('Компания аккаунты'), findsOneWidget);
  });

  testWidgets('320 dp, 200 % text, dark: all tabs lay out without overflow', (t) async {
    await shell(t, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    for (final k in ['tab-team', 'tab-profile', 'tab-queue', 'tab-overview']) {
      await tab(t, k);
      expect(t.takeException(), isNull, reason: k);
    }
  });

  test('settings persist and ignore unknown values', () async {
    final store = InMemoryStore();
    final a = AppSettings(store: store);
    await a.setTheme(ThemeMode.light);
    await a.setLanguage('en');
    await a.setLanguage('zz');
    final b = AppSettings(store: store);
    await b.load();
    expect(b.themeMode, ThemeMode.light);
    expect(b.locale, const Locale('en'));
  });
}
