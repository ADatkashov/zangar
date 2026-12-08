import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';

import 'ui_test.dart' show FakeApi, job;

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

Future<AppSettings> boot(WidgetTester t, FakeApi api, {Size size = const Size(400, 800), double textScale = 1, Brightness brightness = Brightness.light}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final store = InMemoryStore();
  final session = IdentitySession(config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'), store: store, browser: _Browser());
  final auth = ProAuth(session: session);
  final settings = AppSettings();
  await t.pumpWidget(ProApp(auth: auth, api: api, settings: settings));
  expect(find.byKey(const Key('splash')), findsOneWidget); // restoring
  return settings;
}

class _ShellHost extends StatelessWidget {
  const _ShellHost({required this.api, required this.settings, required this.onSignOut});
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
          home: ProShell(api: api, settings: settings, onSignOut: onSignOut),
        ),
      );
}

Future<AppSettings> shell(WidgetTester t, FakeApi api, {Size size = const Size(400, 800), double textScale = 1, Brightness brightness = Brightness.light, VoidCallback? onSignOut}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final settings = AppSettings();
  await t.pumpWidget(_ShellHost(api: api, settings: settings, onSignOut: onSignOut ?? () {}));
  await t.pumpAndSettle();
  return settings;
}

Future<void> tab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('notifications tab lists server events in plain words and marks them read', (t) async {
    final api = FakeApi([])
      ..feedData = Feed(unread: 1, items: [FeedItem(id: 1, bookingId: 'o1', serviceTitle: 'Электрик', action: 'assign', status: 'pending', at: DateTime(2026, 12, 8, 10), read: false)]);
    await shell(t, api);

    await tab(t, 'tab-notifications');
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
    expect(find.text('Назначено задание'), findsOneWidget);
    expect(api.feedRead, isTrue);
  });

  testWidgets('splash shows while the session is restored', (t) async {
    await boot(t, FakeApi([]));
  });

  testWidgets('active tab shows open jobs only, history shows completed only', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'a'), job(JobStatus.completed, id: 'c')]);
    await shell(t, api);
    expect(find.byKey(const Key('job-a')), findsOneWidget);
    expect(find.byKey(const Key('job-c')), findsNothing);
    await tab(t, 'tab-history');
    expect(find.byKey(const Key('job-c')), findsOneWidget);
    expect(find.byKey(const Key('job-a')), findsNothing);
  });

  testWidgets('a job finished on the server appears in history after switching tabs (always reloaded)', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'a')]);
    await shell(t, api);
    api.jobs = [job(JobStatus.completed, id: 'a')];
    await tab(t, 'tab-history');
    expect(find.byKey(const Key('job-a')), findsOneWidget);
    await tab(t, 'tab-active');
    expect(find.byKey(const Key('jobs-empty')), findsOneWidget);
  });

  testWidgets('empty states are specific to the tab', (t) async {
    await shell(t, FakeApi([]));
    expect(find.text('Нет активных заказов'), findsOneWidget);
    await tab(t, 'tab-history');
    expect(find.text('История пуста'), findsOneWidget);
  });

  testWidgets('profile: theme and language apply immediately, help is honest, sign-out is wired', (t) async {
    var out = 0;
    await shell(t, FakeApi([]), onSignOut: () => out++);
    await tab(t, 'tab-profile');
    expect(find.byKey(const Key('support-body')), findsOneWidget);
    await t.tap(find.byKey(const Key('theme-dark')));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.byKey(const Key('profile')))).brightness, Brightness.dark);
    await t.tap(find.byKey(const Key('set-lang-en')));
    await t.pumpAndSettle();
    expect(find.text('Settings'), findsNothing); // the title is "Profile" in English
    expect(find.text('Profile'), findsWidgets);
    await t.tap(find.byKey(const Key('set-lang-kk')));
    await t.pumpAndSettle();
    expect(find.text('Көмек'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('sign-out')));
    await t.tap(find.byKey(const Key('sign-out')));
    expect(out, 1);
  });

  testWidgets('320 dp, 200 % text, dark: all tabs lay out without overflow', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'a', title: 'Электромонтажные работы с очень длинным названием'), job(JobStatus.completed, id: 'c')]);
    await shell(t, api, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
    for (final k in ['tab-history', 'tab-profile', 'tab-active']) {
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
