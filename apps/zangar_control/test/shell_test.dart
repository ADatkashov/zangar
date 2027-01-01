import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

class _Host extends StatelessWidget {
  const _Host({required this.api, required this.partners, required this.settings, required this.onSignOut, this.catalog, this.orders});
  final FakeApi api;
  final FakePartners partners;
  final AppSettings settings;
  final VoidCallback onSignOut;
  final FakeCatalog? catalog;
  final FakeOrders? orders;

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
          home: ControlShell(api: api, partners: partners, support: FakeSupport(), catalog: catalog, orders: orders, settings: settings, onSignOut: onSignOut),
        ),
      );
}

Future<FakeApi> shell(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1, Brightness brightness = Brightness.light, VoidCallback? onSignOut, FakeApi? disputes, bool withCatalog = false, bool withOrders = false}) async {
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
  await t.pumpWidget(_Host(api: api, partners: FakePartners(), settings: AppSettings(), onSignOut: onSignOut ?? () {}, catalog: withCatalog ? FakeCatalog() : null, orders: withOrders ? FakeOrders() : null));
  await t.pumpAndSettle();
  return api;
}

/// The dashboard list is lazy: blocks below the direction card are built once scrolled to.
Future<void> reveal(WidgetTester t, String key, {double delta = 200}) async {
  await t.scrollUntilVisible(
    find.byKey(Key(key)),
    delta,
    scrollable: find.descendant(of: find.byKey(const Key('overview-scroll')), matching: find.byType(Scrollable)).first,
  );
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, String key) async {
  // Compact layout keeps four primary destinations in the bottom bar; the rest
  // live in the drawer behind tab-more (and may need scrolling into view).
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
  }
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.byKey(Key(key)),
      120,
      scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first,
    );
    await t.pumpAndSettle();
  }
  // A drawer entry can be built just below the fold.
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('overview links to disputes, partners remain reachable and sign-out is in profile', (t) async {
    var out = 0;
    await shell(t, onSignOut: () => out++);
    final disputes = find.byKey(const Key('overview-disputes'));
    await reveal(t, 'overview-disputes');
    expect(find.descendant(of: disputes, matching: find.text('1')), findsOneWidget);
    await t.tap(disputes);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
    expect(find.byKey(const Key('sign-out')), findsNothing);
    await tab(t, 'tab-business');
    expect(find.byKey(const Key('biz-create-partner')), findsOneWidget);
    await t.tap(find.byKey(const Key('biz-create-partner')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('partner-name')), findsOneWidget);
    Navigator.of(t.element(find.byKey(const Key('partner-name')))).pop();
    await t.pumpAndSettle();
    await tab(t, 'tab-settings');
    await t.scrollUntilVisible(find.byKey(const Key('support-body')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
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
    await reveal(t, 'overview-disputes');
    expect(find.descendant(of: disputes, matching: find.text('≥200')), findsOneWidget);
    api.listError = StateError('offline');

    // The phone Today has no refresh button: pull down from the top.
    await reveal(t, 'overview-support', delta: -200);
    await t.fling(find.byKey(const Key('overview-scroll')), const Offset(0, 500), 1500);
    await t.pumpAndSettle();
    await reveal(t, 'overview-disputes');
    expect(find.descendant(of: disputes, matching: find.text('Не удалось загрузить')), findsOneWidget);
    await reveal(t, 'overview-support');
    expect(find.descendant(of: support, matching: find.text('0')), findsOneWidget);
  });

  testWidgets('wide Control uses the sidebar and the disputes table', (t) async {
    await shell(t, size: const Size(1200, 800));
    expect(find.byKey(const Key('control-sidebar')), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await tab(t, 'tab-disputes-support');
    expect(find.byKey(const Key('disputes-table')), findsOneWidget);
    expect(find.text('b-d1'), findsOneWidget);
    await t.tap(find.byKey(const Key('dispute-d1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decide')), findsOneWidget);
  });

  testWidgets('a report resolved elsewhere disappears after switching tabs (always reloaded)', (t) async {
    final api = await shell(t);
    api.items = [];
    await tab(t, 'tab-business');
    await tab(t, 'tab-disputes-support');
    expect(find.byKey(const Key('queue-empty')), findsOneWidget);
  });

  testWidgets('profile: theme and language apply immediately', (t) async {
    await shell(t);
    await tab(t, 'tab-settings');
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
    await shell(t, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark, withCatalog: true, withOrders: true);
    for (final k in [
      'tab-overview',
      'tab-clients',
      'tab-business',
      'tab-specialists',
      'tab-orders',
      'tab-catalog',
      'tab-finance',
      'tab-disputes-support',
      'tab-reviews',
      'tab-marketing',
      'tab-analytics',
      'tab-geography',
      'tab-admins',
      'tab-settings',
    ]) {
      await tab(t, k);
      expect(t.takeException(), isNull, reason: k);
    }
    // Support segment inside disputes & support also fits.
    await tab(t, 'tab-disputes-support');
    final support = find.byKey(const Key('seg-support'));
    await t.ensureVisible(support);
    await t.pumpAndSettle();
    await t.tap(support);
    await t.pumpAndSettle();
    expect(t.widget<ChoiceChip>(support).selected, isTrue);
    expect(t.takeException(), isNull, reason: 'seg-support');
  });

  testWidgets('wide: all 14 canonical sections reachable; blocked ones explain why', (t) async {
    await shell(t, size: const Size(1440, 900), withCatalog: true, withOrders: true);
    expect(find.byKey(const Key('control-sidebar')), findsOneWidget);
    for (final k in [
      'tab-overview',
      'tab-clients',
      'tab-business',
      'tab-specialists',
      'tab-orders',
      'tab-catalog',
      'tab-finance',
      'tab-disputes-support',
      'tab-reviews',
      'tab-marketing',
      'tab-analytics',
      'tab-geography',
      'tab-admins',
      'tab-settings',
    ]) {
      await tab(t, k);
      expect(t.takeException(), isNull, reason: k);
    }
    await tab(t, 'tab-finance');
    expect(find.byKey(const Key('section-finance')), findsOneWidget);
    expect(find.byKey(const Key('payment-pay-1')), findsOneWidget);
    await tab(t, 'tab-admins');
    expect(find.textContaining('Недостаточно прав'), findsOneWidget);
    await tab(t, 'tab-specialists');
    expect(find.byKey(const Key('section-specialists')), findsOneWidget);
    await tab(t, 'tab-disputes-support');
    await t.tap(find.byKey(const Key('seg-support')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tab-body-support')), findsOneWidget);
  });

  testWidgets('dashboard renders KPI, dynamics, statuses and latest orders from control lists', (t) async {
    await shell(t, size: const Size(1440, 900), withCatalog: true, withOrders: true);
    expect(find.byKey(const Key('dash-dynamics')), findsOneWidget);
    expect(find.byKey(const Key('dash-statuses')), findsOneWidget);
    await reveal(t, 'dash-latest');
    await reveal(t, 'period-month', delta: -200);
    expect(find.text('Все заказы'), findsOneWidget);
    await t.tap(find.byKey(const Key('period-month')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await reveal(t, 'dash-latest');
    await t.tap(find.text('Все заказы'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('section-orders')), findsOneWidget);
  });

  testWidgets('access denied screen (slot 005) offers home and settings exits', (t) async {
    var home = 0;
    var settings = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AccessDeniedScreen(
          key: const Key('forbidden'),
          onHome: () => home++,
          onSettings: () => settings++,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
    await t.tap(find.byKey(const Key('access-home')));
    await t.pumpAndSettle();
    expect(home, 1);
    await t.tap(find.byKey(const Key('access-settings')));
    await t.pumpAndSettle();
    expect(settings, 1);
    expect(t.takeException(), isNull);
  });

  for (final language in ['ru', 'kk', 'en']) {
    testWidgets('403 exits remain reachable at 320 dp and 200% text in $language', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 420));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final exits = <String>[];
      await t.pumpWidget(MaterialApp(
        theme: zangarDarkTheme(),
        locale: Locale(language),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 420), textScaler: TextScaler.linear(2)),
          child: AccessDeniedScreen(onHome: () => exits.add('home'), onSettings: () => exits.add('settings')),
        ),
      ));
      await t.pumpAndSettle();
      for (final exit in ['home', 'settings']) {
        final button = find.byKey(Key('access-$exit'));
        await t.ensureVisible(button);
        await t.pumpAndSettle();
        await t.tap(button);
        await t.pumpAndSettle();
      }
      expect(exits, ['home', 'settings']);
      expect(t.takeException(), isNull);
    });
  }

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

  testWidgets('wide layout: a pushed detail screen keeps the sidebar and top bar', (t) async {
    await shell(t, size: const Size(1400, 900));
    await tab(t, 'tab-disputes-support');
    await t.tap(find.byKey(const Key('dispute-d1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theme-toggle')), findsOneWidget); // top bar still there
    expect(find.byKey(const Key('tab-disputes-support')), findsOneWidget); // sidebar still there
    expect(find.byKey(const Key('dispute-actions')), findsOneWidget); // the detail is open
  });
}
