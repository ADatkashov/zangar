import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';

/// Goldens of the four checkout screens (layout regression, not a pixel comparison with the mock-ups). Test data only; the map is a
/// stand-in and no photos are fetched. Regenerate with `flutter test --update-goldens test/checkout_golden_test.dart`.
void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    testWidgets('checkout screens golden in the $theme theme', (t) async {
      await t.runAsync(() async {
        await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        final golos = FontLoader('packages/zangar_design/Golos Text');
        for (final weight in ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
          golos.addFont(Future.value(ByteData.sublistView(File('../../packages/zangar_design/fonts/GolosText_$weight.ttf').readAsBytesSync())));
        }
        await golos.load();
        for (final name in ['Manrope', 'Inter']) {
          final bytes = File('../../packages/zangar_design/fonts/$name-Variable.ttf').readAsBytesSync();
          await (FontLoader('packages/zangar_design/$name')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      });
      if (dark) {
        t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      final b = FakeBackend(services: [electrician]);
      final map = FakeMapHandle();
      final picker = FakePicker();
      await signedIn(t, b, picker: picker, uploader: FakeUploader(), location: FakeLocation(), mapBuilder: map.builder, wrap: (app) => RepaintBoundary(key: const Key('golden'), child: app));

      Future<void> tapKey(String k) async {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(k)));
        await pause(t);
      }

      Future<void> shot(String name) async {
        await t.pumpAndSettle();
        await expectLater(find.byKey(const Key('golden')), matchesGoldenFile('goldens/checkout-$name-$theme.png'));
      }

      await tapKey('service-el');
      await tapKey('order-button');
      await tapKey('checkout-time');
      await tapKey('slot-14:00');
      await tapKey('checkout-description-row');
      await t.enterText(find.byKey(const Key('checkout-description')), 'Не работает розетка на кухне, нужна замена.');
      await tapKey('add-photo');
      await tapKey('photo-gallery');
      await tapKey('add-photo');
      await tapKey('photo-camera');
      await tapKey('checkout-next');
      await t.tap(find.descendant(of: find.byKey(const Key('urgent-row')), matching: find.byType(InkWell)).first);
      await t.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await shot('details');

      await tapKey('checkout-address-row');
      map.pan(43.2389, 76.8897);
      await t.pump(const Duration(milliseconds: 700));
      await pause(t);
      await t.enterText(find.byKey(const Key('address-entrance')), '2');
      await t.enterText(find.byKey(const Key('address-floor')), '5');
      await t.enterText(find.byKey(const Key('address-apartment')), '12');
      FocusManager.instance.primaryFocus?.unfocus();
      await shot('address');

      await tapKey('checkout-next');
      await shot('filled');

      await tapKey('checkout-next');
      await shot('placed');
    });
  }
}
