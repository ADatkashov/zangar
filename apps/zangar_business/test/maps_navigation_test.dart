import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import 'order_fixtures.dart';
import 'service_fixtures.dart' show FakeServices;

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

class _Session implements IdentitySession {
  @override
  Stream<IdentityEvent> get events => const Stream.empty();

  @override
  Future<bool> restore() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Order _order(OrderStatus status, {double? latitude = 43.238949, double? longitude = 76.889709, String street = 'Абая 10'}) => Order(
      id: 'o1',
      status: status,
      serviceTitle: 'Электрик',
      slot: DateTime(2026, 12, 8, 10),
      street: street,
      apartment: '25',
      version: 1,
      serviceId: 'svc1',
      customerName: 'Айгерим Н.',
      latitude: latitude,
      longitude: longitude,
    );

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(400, 900) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
}

Future<void> _pumpOrder(WidgetTester t, Order order, _Links links) async {
  _phone(t);
  final launcher = MapsLauncher(links: links, platform: TargetPlatform.android, isWeb: false);
  await t.pumpWidget(MaterialApp(
    theme: businessLightTheme(),
    builder: (_, child) => MapsScope(launcher: launcher, child: child!),
    home: OrderScreen(api: FakeApi([order]), order: order, orderMapBuilder: (_, _, _) => const SizedBox()),
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('app scope: an order opened from the list shows the point from coordinates only and the choice is remembered in the settings store', (t) async {
    _phone(t);
    final links = _Links();
    final store = InMemoryStore();
    final settings = AppSettings(store: store);
    final auth = BizAuth(session: _Session());
    final launcher = MapsLauncher(store: settings.navigatorStore, links: links, platform: TargetPlatform.android, isWeb: false);
    await t.pumpWidget(BusinessApp(
      auth: auth,
      // A pending request opens the decision screen, whose address row opens the point without an in-app map.
      api: FakeApi([_order(OrderStatus.pending)]),
      services: FakeServices(),
      settings: settings,
      maps: launcher,
    ));
    await auth.bootstrap();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-queue')));
    await t.pumpAndSettle();

    await _tap(t, find.byKey(const Key('order-o1')));
    await _tap(t, find.byKey(const Key('incoming-open-map')));
    await _tap(t, find.byKey(const Key('maps-remember')));
    await _tap(t, find.byKey(const Key('maps-app-dgis')));

    expect(links.opened.single.toString(), 'dgis://2gis.ru/geo/76.889709,43.238949');
    expect(await store.read(NavigatorChoiceStore.key), 'dgis');
    await launcher.setPreferred(null);
    expect(await store.read(NavigatorChoiceStore.key), isNull);
  });

  testWidgets('before the start the address row opens the point in a maps app (V3.1: no embedded map)', (t) async {
    final links = _Links();
    await _pumpOrder(t, _order(OrderStatus.confirmed), links);
    expect(find.byKey(const Key('order-map')), findsNothing);
    await _tap(t, find.byKey(const Key('order-address')));
    await _tap(t, find.byKey(const Key('maps-app-dgis')));
    expect(links.opened.single.toString(), 'dgis://2gis.ru/geo/76.889709,43.238949');
    expect(find.byKey(const Key('map-route')), findsOneWidget);
  });

  testWidgets('an order under way has no embedded map: the address row opens the point (BZ-V3-035)', (t) async {
    final links = _Links();
    await _pumpOrder(t, _order(OrderStatus.inProgress), links);
    expect(find.byKey(const Key('order-map')), findsNothing);
    expect(find.byKey(const Key('map-route')), findsNothing);
    await _tap(t, find.byKey(const Key('order-address')));
    await _tap(t, find.byKey(const Key('maps-app-dgis')));
    expect(links.opened.single.toString(), 'dgis://2gis.ru/geo/76.889709,43.238949');
  });

  testWidgets('a completed order offers both actions and keeps the in-app map', (t) async {
    final links = _Links();
    await _pumpOrder(t, _order(OrderStatus.completed), links);
    expect(find.byKey(const Key('order-map')), findsOneWidget);
    await _tap(t, find.byKey(const Key('map-show')));
    await _tap(t, find.byKey(const Key('maps-app-dgis')));
    expect(links.opened.single.toString(), 'dgis://2gis.ru/geo/76.889709,43.238949');
    expect(find.byKey(const Key('order-map')), findsOneWidget);
  });

  testWidgets('without coordinates the address can only be copied: no route and no URL', (t) async {
    final links = _Links();
    await _pumpOrder(t, _order(OrderStatus.arrived, latitude: null, longitude: null), links);
    expect(find.byKey(const Key('map-route')), findsNothing);
    await _tap(t, find.byKey(const Key('order-address'))); // no point, no map: the address row offers the copy
    expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
    expect(find.byKey(const Key('maps-app-dgis')), findsNothing);
    expect(links.opened, isEmpty);
  });

  testWidgets('without coordinates and address nothing is drawn', (t) async {
    await _pumpOrder(t, _order(OrderStatus.arrived, latitude: null, longitude: null, street: ''), _Links());
    expect(find.byKey(const Key('map-show')), findsNothing);
    expect(find.byKey(const Key('map-route')), findsNothing);
  });

  testWidgets('a cancelled order offers no route', (t) async {
    await _pumpOrder(t, _order(OrderStatus.cancelled), _Links());
    await _tap(t, find.byKey(const Key('closed-row-details')));
    expect(find.byKey(const Key('map-show')), findsOneWidget);
    expect(find.byKey(const Key('map-route')), findsNothing);
  });

  testWidgets('profile: navigator setting is shown; the company address has no coordinates, so no map button', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(
      theme: businessLightTheme(),
      home: ProfileScreen(
        settings: AppSettings(),
        onSignOut: () {},
        companyLoader: (_) async => const CompanyProfile(tradeName: 'Fixture', address: 'Абая 1'),
      ),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-app-settings')));
    await t.pumpAndSettle();
    final scroll = find.descendant(of: find.byKey(const Key('app-settings')), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('navigator-preference')), 100, scrollable: scroll);
    expect(find.byKey(const Key('map-show')), findsNothing);
    expect(find.text('Always ask'), findsOneWidget);
  });
}
