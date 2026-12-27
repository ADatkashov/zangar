import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/navigator_store.dart';
import 'package:zangar_control/shell/profile_screen.dart';
import 'package:zangar_control/ui/order_info_card.dart';
import 'package:zangar_control/ui/order_overview_tab.dart';
import 'package:zangar_control/ui/orders_map_view.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import 'orders_test.dart' show FakeOrders;

class _Links implements MapLinks {
  final opened = <Uri>[];

  @override
  Future<bool> canOpen(Uri uri) async => uri.scheme == 'dgis';

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

final _noPoint = ControlOrder(
  id: 'np',
  status: 'accepted',
  serviceTitle: 'Электрик',
  partnerName: 'Мастер ТОО',
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  createdAt: DateTime(2026, 12, 7, 9),
);

Future<_Links> _pump(WidgetTester t, Widget child, {bool web = false, MapsLauncher? launcher, _Links? links}) async {
  t.view.physicalSize = const Size(1600, 3200);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final fake = links ?? _Links();
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (_, c) => MapsScope(
        launcher: launcher ?? MapsLauncher(links: fake, platform: TargetPlatform.android, isWeb: web), child: c!),
    home: Scaffold(body: child),
  ));
  await t.pump();
  return fake;
}

/// The KUNDE map never settles in a widget test: bounded pumps only.
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pump();
  await t.tap(find.byKey(Key(key)));
  await _settle(t);
}

void main() {
  testWidgets('order overview routes to the backend point; only coordinates leave the app', (t) async {
    final links = await _pump(t, OrderOverviewTab(order: FakeOrders.orderWithPoint, events: const []));
    await _tap(t, 'map-route');
    await _tap(t, 'maps-app-dgis');
    expect(links.opened.single.toString(), 'dgis://2gis.ru/routeSearch/rsType/car/to/76.925100,43.236600');
  });

  testWidgets('order without coordinates offers only address copying, no route', (t) async {
    final links = await _pump(t, OrderOverviewTab(order: _noPoint, events: const []));
    expect(find.byKey(const Key('map-route')), findsNothing);
    await _tap(t, 'map-show');
    expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
    expect(find.byKey(const Key('maps-app-dgis')), findsNothing);
    expect(links.opened, isEmpty);
  });

  testWidgets('order info card (estimate and payment tabs) carries both actions', (t) async {
    await _pump(t, OrderInfoCard(order: FakeOrders.orderWithPoint));
    expect(find.byKey(const Key('map-show')), findsOneWidget);
    expect(find.byKey(const Key('map-route')), findsOneWidget);
  });

  testWidgets('web console opens a web map', (t) async {
    final links = await _pump(t, OrderInfoCard(order: FakeOrders.orderWithPoint), web: true);
    await _tap(t, 'map-show');
    await _tap(t, 'maps-web-googleMaps');
    expect(links.opened.single.scheme, 'https');
  });

  testWidgets('orders map row opens its point externally', (t) async {
    final links = await _pump(t, OrdersMapView(orders: [FakeOrders.orderWithPoint], onOpen: (_) => fail('row must not open')));
    await _tap(t, 'ord-map-open-${FakeOrders.orderWithPoint.id}');
    await _tap(t, 'maps-app-dgis');
    expect(links.opened.single.scheme, 'dgis');
  });

  testWidgets('settings offer the navigator choice and keep it in the secure store', (t) async {
    final store = InMemoryStore();
    final launcher = MapsLauncher(store: SecureNavigatorStore(store), links: _Links(), platform: TargetPlatform.android, isWeb: false);
    await _pump(t, ProfileScreen(settings: AppSettings(), onSignOut: () {}), launcher: launcher);
    await _tap(t, 'navigator-preference');
    await _tap(t, 'navigator-choice-dgis');
    expect(await store.read(NavigatorChoiceStore.key), 'dgis');
    await launcher.setPreferred(null);
    expect(await store.read(NavigatorChoiceStore.key), isNull);
  });

  testWidgets('settings on the web have no navigator row', (t) async {
    await _pump(t, ProfileScreen(settings: AppSettings(), onSignOut: () {}), web: true);
    expect(find.byKey(const Key('navigator-preference')), findsNothing);
  });
}
