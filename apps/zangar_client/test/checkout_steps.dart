import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'booking_test.dart' show pause;

Future<void> tapKey(WidgetTester t, String k) async {
  await t.ensureVisible(find.byKey(Key(k)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(k)));
  await pause(t);
}

/// Service list -> service details -> checkout details.
Future<void> openCheckout(WidgetTester t) async {
  await tapKey(t, 'service-el');
  await tapKey(t, 'order-button');
}

Future<void> pickSlot(WidgetTester t, [String slot = '14:00']) async {
  await tapKey(t, 'checkout-time');
  await tapKey(t, 'slot-$slot');
}

/// Checkout -> the address page (closed by `checkout-next`, "Сохранить адрес").
Future<void> openAddress(WidgetTester t) => tapKey(t, 'checkout-address-row');

/// Checkout -> "Описание и фото" (closed by `checkout-next`, "Готово").
Future<void> openDescription(WidgetTester t) => tapKey(t, 'checkout-description-row');

Future<void> typeAddress(WidgetTester t, String street) async {
  await tapKey(t, 'checkout-address-field');
  await t.enterText(find.byKey(const Key('address-search')), street);
  await t.pump(const Duration(milliseconds: 600));
  await pause(t);
}
