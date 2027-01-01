import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/booking_transport.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/verticals/direction_closed.dart';

import 'booking_test.dart';

/// Home Services with its direction switch off.
class ClosedBackend extends FakeBackend {
  Never _closed() => throw const BookingApiException(403, 'feature_disabled');

  @override
  Future<HomeData> home(String lang) async => _closed();
}

void main() {
  test('only the direction switch counts as closed', () {
    expect(isDirectionClosed(const BookingApiException(403, 'feature_disabled')), isTrue);
    expect(isDirectionClosed(const BookingApiException(403, 'forbidden')), isFalse);
    expect(isDirectionClosed(Exception('offline')), isFalse);
  });

  testWidgets('a closed direction says so on Home instead of a load failure', (t) async {
    await signedIn(t, ClosedBackend(), openServices: false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('direction-closed')), findsOneWidget);
    expect(find.byKey(const Key('home-error')), findsNothing);
    // Orders already placed are served: the state leads to them.
    await t.tap(find.text('К заказам'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('orders-tab-completed')), findsOneWidget);
  });
}
