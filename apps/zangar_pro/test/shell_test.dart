import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/ui/schedule_day_row.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

Future<AppSettings> boot(
  WidgetTester t,
  FakeApi api, {
  Size size = const Size(400, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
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
  final session = IdentitySession(
    config: IdentityConfig.forApp(
      IdentityApp.pro,
      issuer: 'https://idp.test/realms/zangar-dev',
    ),
    store: store,
    browser: _Browser(),
  );
  final auth = ProAuth(session: session);
  final settings = AppSettings();
  await t.pumpWidget(ProApp(auth: auth, api: api, settings: settings));
  expect(find.byKey(const Key('splash')), findsOneWidget); // restoring
  return settings;
}

class _ShellHost extends StatelessWidget {
  const _ShellHost({
    required this.api,
    required this.settings,
    required this.onSignOut,
  });
  final FakeApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => MaterialApp(
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ProShell(api: api, settings: settings, onSignOut: onSignOut),
    ),
  );
}

Future<AppSettings> shell(
  WidgetTester t,
  FakeApi api, {
  Size size = const Size(400, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  VoidCallback? onSignOut,
}) async {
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
  await t.pumpWidget(
    _ShellHost(api: api, settings: settings, onSignOut: onSignOut ?? () {}),
  );
  await t.pumpAndSettle();
  return settings;
}

Future<void> tab(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('restricted account replaces the whole shell (ref 8), retry restores it', (t) async {
    final api = FakeApi([])..meError = const JobsApiException(403, 'account_restricted');
    await shell(t, api);
    expect(find.byKey(const Key('account-restricted')), findsOneWidget);
    expect(find.byKey(const Key('tab-body-home')), findsNothing);
    api.meError = null;
    await t.scrollUntilVisible(find.byKey(const Key('account-restricted-retry')), 120);
    await t.tap(find.byKey(const Key('account-restricted-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('account-restricted')), findsNothing);
    expect(find.byKey(const Key('tab-body-home-1')), findsOneWidget);
  });

  testWidgets(
    'notifications open from the bell, list server events in plain words and mark them read',
    (t) async {
      final api = FakeApi([job(JobStatus.assigned, id: 'o1')])
        ..feedData = Feed(
          unread: 1,
          items: [
            FeedItem(
              id: 1,
              bookingId: 'o1',
              serviceTitle: 'Электрик',
              action: 'assign',
              status: 'pending',
              at: DateTime(2026, 12, 8, 10),
              read: false,
            ),
          ],
        );
      await shell(t, api);

      await tab(t, 'open-notifications');
      expect(find.byKey(const Key('notification-1')), findsOneWidget);
      expect(find.text('Назначен новый заказ'), findsOneWidget);
      // Reading is explicit: opening the list marks nothing.
      expect(api.feedRead, isFalse);
      await t.tap(find.byKey(const Key('ntf-mark-read')));
      await t.pumpAndSettle();
      expect(api.feedRead, isTrue);
      expect(find.byKey(const Key('ntf-mark-read')), findsNothing);
      await t.tap(find.byKey(const Key('notification-1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-back')), findsOneWidget); // the card opens its job (wave 21)
    },
  );

  testWidgets('splash shows while the session is restored', (t) async {
    await boot(t, FakeApi([]));
  });

  testWidgets(
    'orders segments: all shows everything, fresh/history narrow by status',
    (t) async {
      final api = FakeApi([
        job(JobStatus.assigned, id: 'a'),
        job(JobStatus.completed, id: 'c'),
      ]);
      await shell(t, api);
      await tab(t, 'tab-orders');
      expect(find.byKey(const Key('job-a')), findsOneWidget);
      expect(find.byKey(const Key('job-c')), findsOneWidget);
      await tab(t, 'seg-fresh');
      expect(find.byKey(const Key('job-a')), findsOneWidget);
      expect(find.byKey(const Key('job-c')), findsNothing);
      await tab(t, 'seg-history');
      expect(find.byKey(const Key('job-c')), findsOneWidget);
      expect(find.byKey(const Key('job-a')), findsNothing);
    },
  );

  testWidgets(
    'a job finished on the server appears in history after switching tabs (always reloaded)',
    (t) async {
      final api = FakeApi([job(JobStatus.inProgress, id: 'a')]);
      await shell(t, api);
      await tab(t, 'tab-orders');
      await tab(t, 'seg-history');
      expect(find.byKey(const Key('jobs-empty')), findsOneWidget);
      api.jobs = [job(JobStatus.completed, id: 'a')];
      await tab(t, 'tab-home');
      await tab(t, 'tab-orders');
      await tab(t, 'seg-history');
      expect(find.byKey(const Key('job-a')), findsOneWidget);
    },
  );

  testWidgets('empty states are specific to the orders segment', (t) async {
    await shell(t, FakeApi([]));
    await tab(t, 'tab-orders');
    await tab(t, 'seg-fresh');
    expect(find.text('Нет назначенных заказов'), findsOneWidget);
    await tab(t, 'seg-history');
    expect(find.text('История заказов пуста'), findsOneWidget);
  });

  testWidgets(
    'profile: theme and language apply immediately, help is honest, sign-out is wired',
    (t) async {
      var out = 0;
      await shell(t, FakeApi([]), onSignOut: () => out++);
      await tab(t, 'tab-profile');
      await t.scrollUntilVisible(find.byKey(const Key('profile-help')), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(const Key('profile-help')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('profile-help')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('support-body')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.byKey(const Key('support-body')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-body')), findsOneWidget); // help is honest: admin contact, no chat
      Navigator.of(t.element(find.byKey(const Key('support-body')))).pop();
      await t.pumpAndSettle();
      // Theme, language and sign-out are under «Настройки».
      await t.scrollUntilVisible(find.byKey(const Key('profile-app-settings')), -200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(const Key('profile-app-settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('profile-app-settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('settings-theme')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('theme-opt-dark')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('theme-confirm')));
      await t.pumpAndSettle();
      expect(
        Theme.of(t.element(find.byKey(const Key('app-settings')))).brightness,
        Brightness.dark,
      );
      await t.ensureVisible(find.byKey(const Key('settings-language')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('settings-language')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('lang-opt-en')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('lang-confirm')));
      await t.pumpAndSettle();
      expect(find.text('App settings'), findsOneWidget);
      await t.tap(find.byKey(const Key('settings-language')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('lang-opt-kk')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('lang-confirm')));
      await t.pumpAndSettle();
      Navigator.of(t.element(find.byKey(const Key('app-settings')))).pop();
      await t.pumpAndSettle();
      expect(find.text('Көмек және қолдау'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('profile-app-settings')), -200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(const Key('profile-app-settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('profile-app-settings')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('settings-sign-out')), 200, scrollable: find.byType(Scrollable).last);
      await t.ensureVisible(find.byKey(const Key('settings-sign-out')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('settings-sign-out')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('logout-confirm')), findsOneWidget);
      await t.tap(find.byKey(const Key('logout-confirm')));
      expect(out, 1);
    },
  );

  testWidgets('320 dp, 200 % text, dark: all tabs lay out without overflow', (
    t,
  ) async {
    final api = FakeApi([
      job(
        JobStatus.assigned,
        id: 'a',
        title: 'Электромонтажные работы с очень длинным названием',
      ),
      job(JobStatus.completed, id: 'c'),
    ]);
    await shell(
      t,
      api,
      size: const Size(320, 640),
      textScale: 2,
      brightness: Brightness.dark,
    );
    for (final k in ['tab-orders', 'tab-schedule', 'tab-profile', 'tab-home']) {
      await tab(t, k);
      expect(t.takeException(), isNull, reason: k);
    }
  });

  testWidgets(
    'schedule day badges are never truncated at 320/369/450 dp and 200 % text',
    (t) async {
      final now = CityTime.now();
      final slot = DateTime(now.year, now.month, now.day, 9);
      for (final (size, scale) in [
        (const Size(369, 800), 1.0),
        (const Size(450, 800), 1.0),
        (const Size(320, 640), 1.0),
        (const Size(320, 640), 2.0),
      ]) {
        final api = FakeApi([
          job(
            JobStatus.inProgress,
            id: 'p',
            slot: slot,
            orderNumber: 'Z-100147',
          ),
          job(JobStatus.accepted, id: 'q', slot: slot, orderNumber: 'Z-100148'),
        ]);
        await shell(t, api, size: size, textScale: scale);
        await tab(t, 'tab-schedule');
        expect(t.takeException(), isNull, reason: '$size x$scale');
        // The status leads the second line of each row.
        final pills = find.descendant(
          of: find.byType(ScheduleDayRow),
          matching: find.textContaining(' · Абая'),
        );
        expect(pills, findsAtLeastNWidgets(2));
        for (final e in pills.evaluate()) {
          final p = t.renderObject<RenderParagraph>(find.byWidget(e.widget));
          // Wraps (no maxLines) and never ellipsizes the status label.
          expect(p.maxLines, isNull, reason: '$size x$scale');
          expect(p.overflow, isNot(TextOverflow.ellipsis));
          expect(p.didExceedMaxLines, isFalse, reason: '$size x$scale');
        }
      }
    },
  );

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
