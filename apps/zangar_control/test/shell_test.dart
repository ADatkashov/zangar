import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

class _Host extends StatelessWidget {
  const _Host({required this.api, required this.partners, required this.settings, required this.onSignOut});
  final FakeApi api;
  final FakePartners partners;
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
          home: ControlShell(api: api, partners: partners, support: FakeSupport(), settings: settings, onSignOut: onSignOut),
        ),
      );
}

Future<FakeApi> shell(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1, Brightness brightness = Brightness.light, VoidCallback? onSignOut, FakeApi? disputes}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final api = disputes ?? FakeApi([dispute()]);
  await t.pumpWidget(_Host(api: api, partners: FakePartners(), settings: AppSettings(), onSignOut: onSignOut ?? () {}));
  await t.pumpAndSettle();
  return api;
}

Future<void> tab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('overview links to disputes, partners remain reachable and sign-out is in profile', (t) async {
    var out = 0;
    await shell(t, onSignOut: () => out++);
    final disputes = find.byKey(const Key('overview-disputes'));
    expect(find.descendant(of: disputes, matching: find.text('1')), findsOneWidget);
    await t.tap(disputes);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
    expect(find.byKey(const Key('sign-out')), findsNothing);
    await tab(t, 'tab-partners');
    expect(find.byKey(const Key('partner-name')), findsOneWidget);
    await tab(t, 'tab-profile');
    expect(find.byKey(const Key('support-body')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('sign-out')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sign-out')));
    expect(out, 1);
  });

  testWidgets('overview uses a lower bound at the API limit and keeps queue failures independent', (t) async {
    final api = FakeApi([for (var i = 0; i < 200; i++) dispute(id: 'dispute-$i')]);
    await shell(t, disputes: api);
    final disputes = find.byKey(const Key('overview-disputes'));
    final support = find.byKey(const Key('overview-support'));
    expect(find.descendant(of: disputes, matching: find.text('≥200')), findsOneWidget);
    api.listError = StateError('offline');

    await t.tap(find.byKey(const Key('overview-refresh')));
    await t.pumpAndSettle();
    expect(find.descendant(of: disputes, matching: find.text('Не удалось загрузить')), findsOneWidget);
    expect(find.descendant(of: support, matching: find.text('0')), findsOneWidget);
  });

  testWidgets('wide Control uses the rail and the disputes table', (t) async {
    await shell(t, size: const Size(1200, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    await tab(t, 'tab-queue');
    expect(find.byKey(const Key('disputes-table')), findsOneWidget);
    expect(find.text('b-d1'), findsOneWidget);
    await t.tap(find.byKey(const Key('dispute-d1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decide')), findsOneWidget);
  });

  testWidgets('a report resolved elsewhere disappears after switching tabs (always reloaded)', (t) async {
    final api = await shell(t);
    api.items = [];
    await tab(t, 'tab-partners');
    await tab(t, 'tab-queue');
    expect(find.byKey(const Key('queue-empty')), findsOneWidget);
  });

  testWidgets('profile: theme and language apply immediately', (t) async {
    await shell(t);
    await tab(t, 'tab-profile');
    await t.tap(find.byKey(const Key('theme-dark')));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.byKey(const Key('profile')))).brightness, Brightness.dark);
    await t.tap(find.byKey(const Key('set-lang-en')));
    await t.pumpAndSettle();
    expect(find.text('Operator account'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-lang-kk')));
    await t.pumpAndSettle();
    expect(find.text('Қызметтік аккаунт'), findsOneWidget);
  });

  testWidgets('320 dp, 200 % text, dark: all tabs lay out without overflow', (t) async {
    await shell(t, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    for (final k in ['tab-support', 'tab-partners', 'tab-profile', 'tab-queue', 'tab-overview']) {
      await tab(t, k);
      expect(t.takeException(), isNull, reason: k);
    }
  });

  test('settings persist and ignore unknown values', () async {
    final store = InMemoryStore();
    final a = AppSettings(store: store);
    await a.setTheme(ThemeMode.dark);
    await a.setLanguage('kk');
    await a.setLanguage('zz');
    final b = AppSettings(store: store);
    await b.load();
    expect(b.themeMode, ThemeMode.dark);
    expect(b.locale, const Locale('kk'));
  });
}
