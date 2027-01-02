import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/catalog_screen.dart';
import 'package:zangar_control/ui/geography_screen.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'marketing_test.dart' show FakeBanners;

/// DEV capture (phone, EN) showed the in-page title duplicating the AppBar, a truncated
/// subtitle, a clipped status chip row and a misaligned category label in Catalog.
Future<void> _pump(WidgetTester t, Widget home, {Size size = const Size(360, 780), String lang = 'en', ThemeData? theme}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: theme ?? zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

/// The test font is much wider than Roboto, so assert the wrap contract (2 lines allowed, never 1)
/// and that the paragraph really lays out on more than one line when it is long.
bool _subtitleSingleLine(WidgetTester t) => t.widget<Text>(find.byKey(const Key('section-subtitle'))).maxLines != 2;

void main() {
  for (final lang in ['en', 'ru', 'kk']) {
    testWidgets('phone catalog ($lang): two chips, the add button and flat rows (9615:422230)', (t) async {
      await _pump(t, CatalogScreen(catalog: FakeCatalog()), lang: lang);
      for (final k in ['cat-seg-services', 'cat-seg-cities', 'service-s1']) {
        final r = t.getRect(find.byKey(Key(k)));
        expect(r.left >= 0 && r.right <= 360, isTrue, reason: '$k must fit the 360 dp viewport, got $r');
      }
      for (final k in ['cat-seg-categories', 'cat-search', 'cat-filters-toggle', 'cat-refresh', 'service-switch-s1', 'service-featured-s1']) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('compact catalog in dark theme renders without overflow', (t) async {
    await _pump(t, CatalogScreen(catalog: FakeCatalog()), theme: zangarDarkTheme());
    expect(find.byKey(const Key('service-s1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('wide catalog keeps the in-page title', (t) async {
    await _pump(t, CatalogScreen(catalog: FakeCatalog()), size: const Size(1280, 900));
    expect(find.text('Service catalog'), findsOneWidget);
  });

  testWidgets('compact geography and marketing: no duplicate title, subtitle not truncated', (t) async {
    await _pump(t, GeographyScreen(api: FakeCatalog()));
    // The phone frame 9615:422243 draws no line under the title.
    expect(find.byKey(const Key('section-subtitle')), findsNothing);
    expect(find.text('Geography'), findsNothing);
    expect(find.byKey(const Key('geo-count')), findsOneWidget);
    expect(find.byKey(const Key('geo-city-almaty')), findsOneWidget);

    await _pump(t, MarketingScreen(api: FakeBanners()));
    expect(_subtitleSingleLine(t), isFalse);
    expect(find.text('Marketing'), findsNothing);
    expect(find.byKey(const Key('mkt-create')), findsOneWidget);
  });

  testWidgets('wide geography keeps the in-page title', (t) async {
    await _pump(t, GeographyScreen(api: FakeCatalog()), size: const Size(1280, 900));
    expect(find.text('Geography'), findsOneWidget);
  });
}
