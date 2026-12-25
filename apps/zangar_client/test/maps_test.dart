import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/navigator_store.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show openHistory, reveal, tapKey;

class _Links implements MapLinks {
  final installed = const {'dgis'};
  final opened = <Uri>[];

  @override
  Future<bool> canOpen(Uri uri) async => installed.contains(uri.scheme);

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// The booking request is where the order's point comes from.
class _Backend extends FakeBackend {
  _Backend(this.latitude, this.longitude) : super(services: [electrician]);

  final double? latitude;
  final double? longitude;

  @override
  Future<BookingRequest> refresh(String id) async => BookingRequest(
        id: id,
        draft: BookingDraft(service: electrician, slot: DateTime(2026, 12, 7, 14), street: 'ул. Абая 1', apartment: '12', latitude: latitude, longitude: longitude),
        status: BookingStatus.confirmed,
      );
}

Future<void> _openOrder(WidgetTester t, {double? lat, double? lon, required MapsLauncher maps}) async {
  await signedIn(t, _Backend(lat, lon), openServices: false, orders: FakeOrdersApi([FakeOrder('a1')]), maps: maps);
  await t.tap(find.byKey(const Key('tab-requests')));
  await pause(t);
  await openHistory(t, 'a1');
}

void main() {
  testWidgets('order details: the route goes to the point of the booking request, with coordinates only', (t) async {
    final links = _Links();
    await _openOrder(t, lat: 43.238949, lon: 76.889709, maps: MapsLauncher(links: links, platform: TargetPlatform.android));
    await tapKey(t, 'map-route');
    await tapKey(t, 'maps-app-dgis');
    expect(links.opened.single.toString(), 'dgis://2gis.ru/routeSearch/rsType/car/to/76.889709,43.238949');
    expect(find.byKey(const Key('order-history')), findsOneWidget);
  });

  testWidgets('order details without coordinates: no route, only copying the address', (t) async {
    final links = _Links();
    await _openOrder(t, maps: MapsLauncher(links: links, platform: TargetPlatform.android));
    await reveal(t, 'history-destination');
    expect(find.byKey(const Key('map-route')), findsNothing);
    await tapKey(t, 'map-show');
    expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
    expect(find.byKey(const Key('maps-app-dgis')), findsNothing);
    expect(links.opened, isEmpty);
  });

  testWidgets('saved address menu offers a route only when the address has a point', (t) async {
    final links = _Links();
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, maps: MapsLauncher(links: links, platform: TargetPlatform.android));
    final book = ShellScope.of(t.element(find.byKey(const Key('super-home')))).addresses;
    await book.save(label: 'Дом', street: 'ул. Абая 10', latitude: 43.2, longitude: 76.9);
    await book.save(label: 'Офис', street: 'пр. Достык 5');
    final withPoint = book.items.firstWhere((x) => x.latitude != null);
    final without = book.items.firstWhere((x) => x.latitude == null);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await tapKey(t, 'menu-addresses');

    await tapKey(t, 'address-menu-${without.id}');
    expect(find.byKey(Key('address-route-${without.id}')), findsNothing);
    await tapKey(t, 'address-map-${without.id}');
    expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await pause(t);

    await tapKey(t, 'address-menu-${withPoint.id}');
    await tapKey(t, 'address-route-${withPoint.id}');
    await tapKey(t, 'maps-app-dgis');
    expect(links.opened.single.toString(), 'dgis://2gis.ru/routeSearch/rsType/car/to/76.900000,43.200000');
  });

  testWidgets('settings: the navigator can be chosen and forgotten', (t) async {
    final store = InMemoryStore();
    final maps = MapsLauncher(store: SecureNavigatorStore(store), links: _Links(), platform: TargetPlatform.android);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, maps: maps);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await tapKey(t, 'menu-settings');
    await tapKey(t, 'navigator-preference');
    await tapKey(t, 'navigator-choice-dgis');
    expect(await store.read(NavigatorChoiceStore.key), 'dgis');
    await tapKey(t, 'navigator-preference');
    await tapKey(t, 'navigator-choice-ask');
    expect(await store.read(NavigatorChoiceStore.key), isNull);
  });
}
