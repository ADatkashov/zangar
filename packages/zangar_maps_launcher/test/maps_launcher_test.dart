import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

class FakeLinks implements MapLinks {
  FakeLinks({this.installed = const {}, this.opens = true, this.throws = false});
  final Set<String> installed;
  bool opens;
  final bool throws;
  final opened = <Uri>[];

  @override
  Future<bool> canOpen(Uri uri) async {
    if (throws) throw PlatformException(code: 'x');
    return installed.contains(uri.scheme);
  }

  @override
  Future<bool> open(Uri uri) async {
    if (throws) throw PlatformException(code: 'x');
    opened.add(uri);
    return opens;
  }
}

class MapStore implements NavigatorChoiceStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String? value) async => value == null ? values.remove(key) : values[key] = value;
}

final to = MapDestination.tryParse(43.238949, 76.945465)!;

MapsLauncher launcher(FakeLinks links, {MapStore? store, TargetPlatform platform = TargetPlatform.android, bool isWeb = false}) =>
    MapsLauncher(links: links, store: store, platform: platform, isWeb: isWeb);

Future<void> pump(WidgetTester tester, MapsLauncher l, Widget child, {Brightness brightness = Brightness.light, String lang = 'ru'}) =>
    tester.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, app) => MapsScope(launcher: l, child: app!),
      home: Scaffold(body: child),
    ));

const buttons = MapActionButtons(latitude: 43.238949, longitude: 76.945465, address: 'ул. Абая, 1');

void main() {
  test('invalid backend coordinates are rejected', () {
    for (final (lat, lon) in <(double?, double?)>[
      (null, null), (43, null), (null, 76), (91, 76), (43, 181), (double.nan, 76), (43, double.infinity), (0, 0),
    ]) {
      expect(MapDestination.tryParse(lat, lon), isNull, reason: '$lat,$lon');
    }
  });

  test('links carry only coordinates, in each provider order', () {
    String link(NavApp a, MapAction m, [TargetPlatform p = TargetPlatform.android]) => Uri.decodeFull(a.appUri(m, to, p).toString());
    expect(link(NavApp.dgis, MapAction.route), 'dgis://2gis.ru/routeSearch/rsType/car/to/76.945465,43.238949');
    expect(link(NavApp.yandexMaps, MapAction.route), 'yandexmaps://maps.yandex.ru/?rtext=~43.238949,76.945465&rtt=auto');
    expect(link(NavApp.yandexMaps, MapAction.show), contains('pt=76.945465,43.238949'));
    expect(link(NavApp.yandexNavigator, MapAction.route), 'yandexnavi://build_route_on_map?lat_to=43.238949&lon_to=76.945465');
    expect(link(NavApp.googleMaps, MapAction.route), 'https://www.google.com/maps/dir/?api=1&destination=43.238949,76.945465');
    expect(link(NavApp.googleMaps, MapAction.route, TargetPlatform.iOS), startsWith('comgooglemaps://?daddr=43.238949,76.945465'));
    expect(link(NavApp.appleMaps, MapAction.route, TargetPlatform.iOS), contains('daddr=43.238949,76.945465'));
  });

  test('platforms: Apple Maps only on iOS, nothing to detect on the web', () async {
    final links = FakeLinks(installed: {'dgis', 'maps'});
    expect(await launcher(links).installed(), [NavApp.dgis]);
    expect(await launcher(links, platform: TargetPlatform.iOS).installed(), [NavApp.dgis, NavApp.appleMaps]);
    expect(await launcher(links, isWeb: true).installed(), isEmpty);
  });

  test('a failing platform channel is not an error for the caller', () async {
    final l = launcher(FakeLinks(throws: true));
    expect(await l.installed(), isEmpty);
    expect(await l.openApp(NavApp.dgis, MapAction.route, to), isFalse);
  });

  testWidgets('sheet lists installed navigators and remembers the choice', (tester) async {
    final links = FakeLinks(installed: {'dgis', 'yandexnavi'});
    final store = MapStore();
    await pump(tester, launcher(links, store: store), buttons);
    await tester.tap(find.byKey(const Key('map-route')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-app-dgis')), findsOneWidget);
    expect(find.byKey(const Key('maps-app-yandexNavigator')), findsOneWidget);
    expect(find.byKey(const Key('maps-app-googleMaps')), findsNothing);
    await tester.tap(find.byKey(const Key('maps-remember')));
    await tester.tap(find.byKey(const Key('maps-app-dgis')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-sheet')), findsNothing);
    expect(store.values[NavigatorChoiceStore.key], 'dgis');

    await tester.tap(find.byKey(const Key('map-route')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-sheet')), findsNothing, reason: 'the remembered navigator opens directly');
    expect(links.opened, hasLength(2));
  });

  testWidgets('no navigator installed: web maps and copy address', (tester) async {
    final links = FakeLinks();
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    await pump(tester, launcher(links), buttons, brightness: Brightness.dark, lang: 'en');
    await tester.tap(find.byKey(const Key('map-show')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-web-dgis')), findsOneWidget);
    await tester.tap(find.byKey(const Key('maps-copy-address')));
    await tester.pumpAndSettle();
    expect(clipboard, 'ул. Абая, 1');
    expect(links.opened, isEmpty);
  });

  testWidgets('a failed launch keeps the sheet and says so', (tester) async {
    await pump(tester, launcher(FakeLinks(installed: {'dgis'}, opens: false)), buttons);
    await tester.tap(find.byKey(const Key('map-route')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('maps-app-dgis')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-sheet')), findsOneWidget);
    expect(find.text('Не удалось открыть карту'), findsOneWidget);
  });

  testWidgets('without a point there is no route and the address never leaves the app', (tester) async {
    final links = FakeLinks(installed: {'dgis'});
    await pump(tester, launcher(links), const MapActionButtons(latitude: null, longitude: null, address: 'ул. Абая, 1'));
    expect(find.byKey(const Key('map-route')), findsNothing);
    await tester.tap(find.byKey(const Key('map-show')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('maps-app-dgis')), findsNothing);
    expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
    expect(links.opened, isEmpty);
  });

  testWidgets('with neither point nor address nothing is drawn', (tester) async {
    await pump(tester, launcher(FakeLinks()), const MapActionButtons(latitude: null, longitude: null));
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('settings tile changes and resets the remembered navigator', (tester) async {
    final store = MapStore();
    await pump(tester, launcher(FakeLinks(installed: {'dgis'}), store: store), const NavigatorPreferenceTile(), lang: 'kk');
    await tester.pumpAndSettle();
    expect(find.text('Әрқашан сұрау'), findsOneWidget);
    await tester.tap(find.byKey(const Key('navigator-preference')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('navigator-choice-dgis')));
    await tester.pumpAndSettle();
    expect(find.text('2GIS'), findsOneWidget);
    await tester.tap(find.byKey(const Key('navigator-preference')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('navigator-choice-ask')));
    await tester.pumpAndSettle();
    expect(store.values, isEmpty);
  });

  test('every language has every text', () {
    final keys = MapStrings.all['ru']!.keys.toSet();
    for (final lang in ['kk', 'en']) {
      expect(MapStrings.all[lang]!.keys.toSet(), keys, reason: lang);
    }
  });
}
