import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';

import 'booking_test.dart' show FakeBackend, electrician, signedIn, lastOrders;
import 'checkout_steps.dart' show openAddress, tapKey, pickSlot, typeAddress;
import 'orders_fakes.dart' show FakeOrder;

/// Screenshot generator for design review. NOT part of the normal run:
///   ZANGAR_SCREENSHOTS=OUT_DIR ZANGAR_FONTS=FLUTTER_SDK/bin/cache/artifacts/material_fonts flutter test test/screenshots_test.dart
/// It renders the screens with REAL fonts (Roboto + Material Icons) and TEST data from FakeBackend. Test data is for layout review only.
Future<void> _fonts(String dir) async {
  Future<ByteData> load(String f) async => ByteData.sublistView(Uint8List.fromList(File('$dir/$f').readAsBytesSync()));
  final roboto = FontLoader('Roboto')
    ..addFont(load('Roboto-Regular.ttf'))
    ..addFont(load('Roboto-Medium.ttf'))
    ..addFont(load('Roboto-Bold.ttf'));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(load('MaterialIcons-Regular.otf'));
  await icons.load();
}

void main() {
  final out = Platform.environment['ZANGAR_SCREENSHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final skip = out == null || fonts == null;

  for (final (name, size) in [('regular', const Size(360, 800)), ('compact', const Size(320, 568))]) {
    testWidgets('screens $name', skip: skip, (t) async {
      await _fonts(fonts!);
      final key = GlobalKey();
      Future<void> shot(String id) async {
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as dynamic;
          final image = await boundary.toImage(pixelRatio: 2.0);
          final bytes = await image.toByteData(format: ImageByteFormat.png);
          File('$out/$name-$id.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      final b = FakeBackend(
        services: [
          electrician,
          const ServiceOffer(id: 'pl', title: 'Сантехник', summary: 'Краны, трубы, установка', priceFromTenge: 8000, masterName: 'Азамат К.'),
          const ServiceOffer(id: 'fu', title: 'Сборка мебели', summary: 'Шкафы, кухни, кровати', priceFromTenge: 10000, masterName: 'Тимур С.'),
        ],
      );
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      // sign-in screen first (before signing in)
      final h = await signedIn(
        t,
        b,
        size: size,
        wrap: (c) => RepaintBoundary(key: key, child: c),
        beforeSignIn: () => shot('1-start'),
      );
      await shot('2-home');
      await tapKey(t, 'service-el');
      await shot('3-service');
      await tapKey(t, 'order-button');
      await pickSlot(t);
      await openAddress(t);
      const street = 'ул. Достык 89';
      await typeAddress(t, street);
      await tapKey(t, 'use-manual');
      await t.enterText(find.widgetWithText(TextField, 'Кв. / офис'), '12');
      await shot('4-schedule');
      await tapKey(t, 'checkout-next');
      expect(find.byKey(const Key('checkout-details')), findsOneWidget);
      await shot('5-review');
      await tapKey(t, 'checkout-next');
      expect(find.byKey(const Key('order-placed')), findsOneWidget);
      await shot('6-pending');
      final request = b.last!;
      lastOrders.orders_.add(
        FakeOrder(request.id, number: request.orderNumber, status: BookingStatus.confirmed, street: street, slot: request.draft.slot),
      );
      await tapKey(t, 'checkout-next');
      expect(find.byKey(const Key('order-history')), findsOneWidget);
      await shot('7-confirmed');
      expect(h.controller, isNotNull);
    });
  }
}
