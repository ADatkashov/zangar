import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/config.dart';
import 'package:zangar_push/zangar_push.dart';

import 'shell_test.dart' show shell, tab;
import 'support/fake_jobs.dart' show FakeApi;

class _NoTransport implements PushTransport {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> openSettings(WidgetTester t) async {
  await tab(t, 'tab-profile');
  await t.scrollUntilVisible(
    find.byKey(const Key('profile-app-settings')),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tab(t, 'profile-app-settings');
}

void main() {
  testWidgets(
    'app settings: rows, version, language/theme and honest absence',
    (t) async {
      await shell(t, FakeApi([]));
      await openSettings(t);
      expect(find.text('Настройки'), findsOneWidget);
      expect(find.byKey(const Key('settings-notifications')), findsOneWidget);
      expect(find.byKey(const Key('settings-marketing')), findsNothing); // no push, no offers row
      expect(find.text('Заказы, сообщения, изменения'), findsOneWidget);
      expect(find.text('Версия ${AppConfig.version}'), findsOneWidget);
      expect(find.byKey(const Key('navigator-preference')), findsNothing); // not in the frame
      // no fake switches for OS permissions / offline mode
      expect(find.byType(Switch), findsNothing);
      await tab(t, 'settings-theme');
      await t.tap(find.byKey(const Key('theme-opt-dark')));
      await t.pumpAndSettle();
      expect(find.text('Тёмная'), findsOneWidget);
      await tab(t, 'settings-about');
      expect(find.byKey(const Key('about-dialog')), findsOneWidget);
    },
  );

  testWidgets(
    'app settings: notifications row opens a screen, sign-out is confirmed',
    (t) async {
      var out = 0;
      await shell(t, FakeApi([]), onSignOut: () => out++);
      await openSettings(t);
      await tab(t, 'settings-notifications');
      expect(find.byKey(const Key('settings-notifications')), findsNothing);
      await t.tap(find.byType(BackButton).first);
      await t.pumpAndSettle();
      await tab(t, 'settings-sign-out');
      expect(find.byKey(const Key('logout-confirm')), findsOneWidget);
      await t.tap(find.byKey(const Key('logout-confirm')));
      await t.pumpAndSettle();
      expect(out, 1);
    },
  );

  testWidgets('app settings: offers and news row appears only with push and opens the consent screen', (t) async {
    PushService.active = PushService(
      app: PushApp.pro,
      transport: _NoTransport(),
      storage: MemoryPushStorage(),
      locale: () => 'ru',
      api: PushApi(
        baseUrl: 'https://api.test',
        send: (_) async => http.Response('{"push":false,"quietStartMinute":1260,"quietEndMinute":540,"maxPerWeek":3}', 200),
      ),
      enabled: false,
    );
    addTearDown(() => PushService.active = null);
    await shell(t, FakeApi([]));
    await openSettings(t);
    expect(find.byKey(const Key('settings-marketing')), findsNothing); // not drawn by 127:203942
    expect(find.textContaining('Включены'), findsOneWidget); // what the server's preferences say
    await tab(t, 'settings-notifications');
    await t.scrollUntilVisible(find.byKey(const Key('settings-marketing')), 200, scrollable: find.byType(Scrollable).last);
    await tab(t, 'settings-marketing');
    expect(t.widget<SwitchListTile>(find.byKey(const Key('marketing-push-switch'))).value, isFalse);
  });

  testWidgets('app settings lays out at 320 dp, 200 % text, dark', (t) async {
    await shell(
      t,
      FakeApi([]),
      size: const Size(320, 640),
      textScale: 2,
      brightness: Brightness.dark,
    );
    await openSettings(t);
    expect(t.takeException(), isNull);
  });
}
