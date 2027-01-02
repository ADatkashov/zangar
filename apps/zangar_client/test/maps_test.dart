import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/navigator_store.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show openHistory, tapKey;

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
  testWidgets('order details draw no address block (not on the V3.1 hub frames)', (t) async {
    await _openOrder(t, lat: 43.238949, lon: 76.889709, maps: MapsLauncher(links: _Links(), platform: TargetPlatform.android));
    expect(find.byKey(const Key('history-destination'), skipOffstage: false), findsNothing);
    expect(find.byKey(const Key('map-route'), skipOffstage: false), findsNothing);
  });

  // 127:104305 draws a row with a chevron and 127:104349 no navigator row: neither has a maps menu.
  testWidgets('a saved address row opens its form, and settings have no navigator row', (t) async {
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
    final book = ShellScope.of(t.element(find.byKey(const Key('super-home')))).addresses;
    await book.save(label: 'Дом', street: 'ул. Абая 10', latitude: 43.2, longitude: 76.9);
    final address = book.items.single;
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await tapKey(t, 'menu-addresses');
    expect(find.byKey(Key('address-menu-${address.id}')), findsNothing);
    await tapKey(t, 'address-${address.id}');
    expect(find.byKey(const Key('address-delete')), findsOneWidget);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.tap(find.byType(ZV31IconButton).last);
    await pause(t);
    await tapKey(t, 'menu-settings');
    expect(find.byKey(const Key('navigator-preference')), findsNothing);
  });

  testWidgets('settings: a remembered navigator can still be forgotten', (t) async {
    final store = InMemoryStore();
    await store.write(NavigatorChoiceStore.key, 'dgis');
    final maps = MapsLauncher(store: SecureNavigatorStore(store), links: _Links(), platform: TargetPlatform.android);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, maps: maps);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await tapKey(t, 'menu-settings');
    await tapKey(t, 'navigator-preference');
    await tapKey(t, 'navigator-choice-ask');
    expect(await store.read(NavigatorChoiceStore.key), isNull);
    expect(find.byKey(const Key('navigator-preference')), findsNothing);
  });
}
