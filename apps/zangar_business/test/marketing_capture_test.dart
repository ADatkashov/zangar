import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/ui/marketing_screen.dart';

import 'marketing_fixtures.dart';
import 'support/shot.dart';

/// Marketing screens with test data (no owner reference exists for this section).
void main() {
  Widget pushed(Widget screen) => Navigator(
    onGenerateInitialRoutes: (_, _) => [
      MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
      MaterialPageRoute<void>(builder: (_) => screen),
    ],
  );

  Future<void> Function(WidgetTester) taps(List<String> keys) => (t) async {
    await t.pumpAndSettle();
    for (final key in keys) {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }
  };

  for (final (mode, locale) in [(ThemeMode.light, 'ru'), (ThemeMode.dark, 'kk'), (ThemeMode.light, 'en')]) {
    final suffix = '${mode.name}-$locale';
    Future<void> shot(WidgetTester t, String name, MarketingServer server, [List<String> keys = const []]) =>
        captureScreen(t, '$name-$suffix', pushed(MarketingScreen(api: server.api)), mode: mode, locale: Locale(locale), settle: taps(keys));

    testWidgets('figures $suffix', skip: !shotsEnabled, (t) => shot(t, 'figures', MarketingServer()));
    testWidgets('codes $suffix', skip: !shotsEnabled, (t) => shot(t, 'codes', MarketingServer(), ['mkt-tab-promos']));
    testWidgets('detail $suffix', skip: !shotsEnabled, (t) => shot(t, 'detail', MarketingServer(), ['mkt-tab-promos', 'mkt-code-c1']));
    testWidgets('form $suffix', skip: !shotsEnabled, (t) => shot(t, 'form', MarketingServer(), ['mkt-tab-promos', 'mkt-new']));
  }
  testWidgets('profile entry', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'profile-entry-light-ru',
      ProfileScreen(settings: AppSettings(), onSignOut: () {}, onOpenServices: () {}, onOpenMarketing: () {}, onOpenReviews: () {}),
    );
  });
  testWidgets('empty, off and offline', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'codes-empty-light-ru', pushed(MarketingScreen(api: MarketingServer(codes: []).api)), settle: taps(['mkt-tab-promos']));
    await captureScreen(t, 'codes-off-light-ru', pushed(MarketingScreen(key: UniqueKey(), api: MarketingServer(enabled: false).api)), settle: taps(['mkt-tab-promos']));
  });
  testWidgets('offline', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'offline-dark-ru', pushed(MarketingScreen(api: (MarketingServer()..offline = true).api)), mode: ThemeMode.dark);
  });
}
