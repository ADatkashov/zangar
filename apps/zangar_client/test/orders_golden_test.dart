import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/models.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'support/stars.dart';

/// Goldens of the three order-management screens (layout regression, not a pixel comparison with the mock-ups). Test data only; photos are
/// not fetched. Regenerate with `flutter test --update-goldens test/orders_golden_test.dart`.
void main() {
  Future<void> fonts(WidgetTester t) => t.runAsync(() async {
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

  final orders = [
    FakeOrder('a1', number: 'ZG-240017', status: BookingStatus.enRoute, master: 'Ерлан С.', title: 'Замена розеток'),
    FakeOrder('a2', number: 'ZG-240021', status: BookingStatus.inProgress, master: 'Ерлан С.', title: 'Установка люстры'),
    completedOrder('c1'),
    completedOrder('c2', reviewed: true),
    FakeOrder('x1', number: 'ZG-240009', status: BookingStatus.cancelled, cancelReason: 'Передумал'),
  ];

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    testWidgets('order screens golden in the $theme theme', (t) async {
      await fonts(t);
      if (dark) {
        t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      final api = FakeOrdersApi(orders);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api, wrap: (app) => RepaintBoundary(key: const Key('golden'), child: app));
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);

      Future<void> shot(String name) async {
        await t.pumpAndSettle();
        await expectLater(find.byKey(const Key('golden')), matchesGoldenFile('goldens/orders-$name-$theme.png'));
      }

      Future<void> tapKey(String k) async {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(k)));
        await pause(t);
      }

      await shot('active');
      await tapKey('orders-tab-completed');
      await shot('completed');
      await tapKey('orders-tab-cancelled');
      await shot('cancelled');
      await tapKey('orders-tab-active');
      await tapKey('order-card-a2');
      await shot('history');
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      await tapKey('orders-tab-completed');
      await tapKey('order-rate-c1');
      await t.tap(star(4));
      await t.pump();
      await shot('review');
    });
  }

  for (final lang in ['kk', 'en']) {
    testWidgets('orders list in $lang', (t) async {
      await fonts(t);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: FakeOrdersApi(orders), wrap: (app) => RepaintBoundary(key: const Key('golden'), child: app));
      t.platformDispatcher.localesTestValue = [Locale(lang)];
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await expectLater(find.byKey(const Key('golden')), matchesGoldenFile('goldens/orders-active-$lang.png'));
    });
  }
}
