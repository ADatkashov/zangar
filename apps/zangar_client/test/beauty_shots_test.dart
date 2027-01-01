// Design captures of the Beauty screens (synthetic data, opt-in: see test/support/shot.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show chooseTime, openBeauty, openFilters, reveal, start, tapKey;
import 'support/shell_steps.dart';
import 'support/shot.dart';

FakeBeauty _data() => FakeBeauty()
  ..favorites = [salonCard()]
  ..appointments = [appointment(), appointment(id: 'a2', status: 'completed', start: '2026-12-02T14:00:00+05:00')]
  ..notices = [
    {'id': 7, 'appointmentId': 'a1', 'appointmentNumber': 'BK-101', 'serviceTitle': 'Женская стрижка', 'action': 'confirm', 'status': 'confirmed', 'at': '2026-12-03T07:00:00+05:00', 'read': false, 'detail': null},
  ];

void main() {
  for (final brightness in Brightness.values) {
    final suffix = brightness.name;
    Future<GlobalKey> boot(WidgetTester t, FakeBeauty beauty) async {
      await loadShotFonts();
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      phoneChrome(t);
      final key = GlobalKey();
      await start(t, beauty, wrap: (app) => RepaintBoundary(key: key, child: app));
      return key;
    }

    testWidgets('catalog and salon $suffix', skip: !shotsEnabled, (t) async {
      final key = await boot(t, _data());
      await showOnHome(t, 'vertical-beauty');
      await shotOf(t, key, 'home-$suffix');
      await openBeauty(t);
      await shotOf(t, key, 'catalog-$suffix');
      await openFilters(t);
      await shotOf(t, key, 'filters-$suffix');
      await tapKey(t, 'filters-apply');
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await shotOf(t, key, 'catalog-list-$suffix');
      await tapKey(t, 'salon-s1');
      await shotOf(t, key, 'salon-top-$suffix');
      await reveal(t, 'salon-page', 'service-o1');
      await tapKey(t, 'service-o1');
      await chooseTime(t);
      await reveal(t, 'time-page', 'slot-16:00');
      await tapKey(t, 'slot-16:00');
      await shotOf(t, key, 'salon-booking-$suffix');
      await tapKey(t, 'booking-book');
      await shotOf(t, key, 'confirm-$suffix');
      await tapKey(t, 'booking-confirm');
      await shotOf(t, key, 'created-$suffix');
    });

    testWidgets('salon tabs $suffix', skip: !shotsEnabled, (t) async {
      final key = await boot(t, _data());
      await openBeauty(t);
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await tapKey(t, 'salon-s1');
      for (final tab in ['masters', 'reviews', 'about']) {
        await reveal(t, 'salon-page', 'salon-tab-$tab');
        await tapKey(t, 'salon-tab-$tab');
        await shotOf(t, key, 'salon-$tab-$suffix');
      }
    });

    testWidgets('orders, visit, payment and review $suffix', skip: !shotsEnabled, (t) async {
      final key = await boot(t, _data());
      await tapKey(t, 'tab-requests');
      await shotOf(t, key, 'orders-$suffix');
      await tapKey(t, 'beauty-order-a1');
      await shotOf(t, key, 'visit-$suffix');
      await reveal(t, 'appointment-page', 'appointment-reschedule');
      await shotOf(t, key, 'visit-actions-$suffix');
      await tapKey(t, 'appointment-reschedule');
      await shotOf(t, key, 'reschedule-$suffix');
      await tapKey(t, 'checkout-back');
      await reveal(t, 'appointment-page', 'appointment-cancel');
      await tapKey(t, 'appointment-cancel');
      await shotOf(t, key, 'cancel-$suffix');
      await tapKey(t, 'cancel-keep');
      // The header has scrolled out of the lazy list here.
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'beauty-order-a2');
      await reveal(t, 'appointment-page', 'appointment-review');
      await shotOf(t, key, 'visit-completed-$suffix');
      await tapKey(t, 'appointment-review');
      await shotOf(t, key, 'review-$suffix');
    });

    testWidgets('favourites, notices and invite $suffix', skip: !shotsEnabled, (t) async {
      final key = await boot(t, _data());
      await tapKey(t, 'tab-profile');
      await shotOf(t, key, 'profile-$suffix');
      await tapKey(t, 'menu-favorites');
      await tapKey(t, 'favorites-tab-beauty');
      await shotOf(t, key, 'favorites-$suffix');
      await tapKey(t, 'checkout-back');
      await reveal(t, 'profile-list', 'menu-invite');
      await tapKey(t, 'menu-invite');
      await shotOf(t, key, 'invite-$suffix');
      await tapKey(t, 'checkout-back');
      await tapKey(t, 'tab-home');
      await showOnHome(t, 'vertical-beauty');
    });

    testWidgets('states $suffix', skip: !shotsEnabled, (t) async {
      final beauty = _data()..salons = [];
      final key = await boot(t, beauty);
      await openBeauty(t);
      await reveal(t, 'beauty-catalog', 'beauty-empty');
      await shotOf(t, key, 'state-empty-$suffix');
      beauty.offline = true;
      await reveal(t, 'beauty-catalog', 'chip-today');
      await tapKey(t, 'chip-today');
      await reveal(t, 'beauty-catalog', 'beauty-error');
      await shotOf(t, key, 'state-offline-$suffix');
    });
  }
}
