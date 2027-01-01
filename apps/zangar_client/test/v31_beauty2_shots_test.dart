// V3.1 captures of the Beauty catalog and booking screens (synthetic data, opt-in: see test/support/shot.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show chooseTime, openBeauty, openFilters, reveal, start, tapKey;
import 'booking_test.dart' show pause;
import 'support/shot.dart';
import 'support/stars.dart';

FakeBeauty _fake() => FakeBeauty()
  ..favorites = [salonCard()]
  ..appointments = [appointment(status: 'pending')];

void main() {
  for (final brightness in Brightness.values) {
    Future<(FakeBeauty, GlobalKey)> open(WidgetTester t, [FakeBeauty? fake]) async {
      await loadShotFonts();
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      phoneChrome(t);
      final key = GlobalKey();
      final beauty = fake ?? _fake();
      await start(t, beauty, size: const Size(390, 844), wrap: (app) => RepaintBoundary(key: key, child: app));
      return (beauty, key);
    }

    Future<void> shot(WidgetTester t, GlobalKey key, String name) => shotOf(t, key, '$name-${brightness.name}');

    testWidgets('catalog and salon ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t);
      await openBeauty(t);
      await shot(t, key, 'catalog');
      await openFilters(t);
      await shot(t, key, 'filters');
      await tapKey(t, 'filters-apply');
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await tapKey(t, 'salon-s1');
      await shot(t, key, 'salon');
      await reveal(t, 'salon-page', 'service-o2');
      await tapKey(t, 'service-o2');
      await shot(t, key, 'salon-picked');
      await chooseTime(t);
      await shot(t, key, 'time');
      await reveal(t, 'time-page', 'slot-16:00');
      await tapKey(t, 'slot-16:00');
      await shot(t, key, 'slots');
      await tapKey(t, 'booking-book');
      await shot(t, key, 'confirm');
    });

    testWidgets('salon tabs ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t);
      await openBeauty(t);
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await tapKey(t, 'salon-s1');
      for (final tab in ['masters', 'reviews', 'about']) {
        await reveal(t, 'salon-page', 'salon-tab-$tab');
        await tapKey(t, 'salon-tab-$tab');
        await pause(t);
        await shot(t, key, 'salon-$tab');
      }
    });

    testWidgets('orders, reschedule, review ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t);
      await tapKey(t, 'tab-requests');
      await shot(t, key, 'orders');
      await tapKey(t, 'beauty-order-a1');
      await reveal(t, 'appointment-page', 'appointment-reschedule');
      await tapKey(t, 'appointment-reschedule');
      await tapKey(t, 'slot-17:00');
      await shot(t, key, 'reschedule');
    });

    testWidgets('review ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t, FakeBeauty()..appointments = [appointment(status: 'completed', start: '2026-12-02T14:00:00+05:00')]);
      await tapKey(t, 'tab-requests');
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'beauty-order-a1');
      await reveal(t, 'appointment-page', 'appointment-review');
      await tapKey(t, 'appointment-review');
      await t.tap(star(4));
      await t.pumpAndSettle();
      await tapKey(t, 'beReviewQuality');
      await shot(t, key, 'review');
    });

    testWidgets('favorites and invite ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t);
      await tapKey(t, 'tab-profile');
      await tapKey(t, 'menu-favorites');
      await tapKey(t, 'favorites-tab-beauty');
      await shot(t, key, 'favorites');
    });

    testWidgets('invite ${brightness.name}', skip: !shotsEnabled, (t) async {
      final (_, key) = await open(t);
      await tapKey(t, 'tab-profile');
      await reveal(t, 'profile-list', 'menu-invite');
      await tapKey(t, 'menu-invite');
      await shot(t, key, 'invite');
    });
  }
}
