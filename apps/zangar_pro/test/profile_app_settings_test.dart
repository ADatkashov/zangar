import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/shell/profile_sheets.dart';

import 'shell_test.dart' show shell, tab;
import 'support/fake_jobs.dart' show FakeApi;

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
      expect(find.text('Настройки приложения'), findsOneWidget);
      expect(find.byKey(const Key('settings-notifications')), findsOneWidget);
      expect(find.text('Заказы, сообщения, изменения'), findsOneWidget);
      expect(find.text('Версия $profileAppVersion'), findsOneWidget);
      expect(find.byKey(const Key('navigator-preference')), findsOneWidget);
      expect(find.text('Всегда спрашивать'), findsOneWidget);
      // no fake switches for OS permissions / offline mode
      expect(find.byType(Switch), findsNothing);
      await tab(t, 'settings-theme');
      await t.tap(find.byKey(const Key('theme-opt-dark')));
      await t.tap(find.byKey(const Key('theme-confirm')));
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
