// V3.1 captures of the Beauty screens (synthetic data, opt-in: see test/support/shot.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show chooseTime, reveal, start, tapKey;
import 'support/shot.dart';

/// A visit with a "from" price and, optionally, the salon's proposed amount.
Map<String, dynamic> _fromVisit({String status = 'confirmed', String? finalStatus, int? agreed}) => appointment(status: status)
  ..['priceType'] = 'from'
  ..['priceFromTenge'] = 5000
  ..['finalPriceTenge'] = finalStatus == null ? null : 7000
  ..['finalPriceStatus'] = finalStatus
  ..['agreedPriceTenge'] = agreed;

void main() {
  final states = <String, Map<String, dynamic>>{
    'visit-confirmed': _fromVisit(),
    'visit-final-amount': _fromVisit(status: 'in_progress', finalStatus: 'proposed'),
    'visit-final-declined': _fromVisit(status: 'in_progress', finalStatus: 'declined'),
    'visit-completed': _fromVisit(status: 'completed', finalStatus: 'accepted', agreed: 7000),
  };
  for (final brightness in Brightness.values) {
    for (final state in states.entries) {
      testWidgets('${state.key} ${brightness.name}', skip: !shotsEnabled, (t) async {
        await loadShotFonts();
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        phoneChrome(t);
        final key = GlobalKey();
        final beauty = FakeBeauty()..appointments = [{...state.value}];
        await start(t, beauty, size: const Size(390, 844), wrap: (app) => RepaintBoundary(key: key, child: app));
        await tapKey(t, 'tab-requests');
        if (state.key == 'visit-completed') await tapKey(t, 'orders-tab-completed');
        await tapKey(t, 'beauty-order-a1');
        await shotOf(t, key, '${state.key}-${brightness.name}');
      });
    }
    testWidgets('salon and confirm ${brightness.name}', skip: !shotsEnabled, (t) async {
      await loadShotFonts();
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      phoneChrome(t);
      final key = GlobalKey();
      await start(t, FakeBeauty(), size: const Size(390, 844), wrap: (app) => RepaintBoundary(key: key, child: app));
      await tapKey(t, 'tab-home');
      await tapKey(t, 'vertical-beauty');
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await tapKey(t, 'salon-s1');
      await reveal(t, 'salon-page', 'service-o2');
      await tapKey(t, 'service-o2');
      await shotOf(t, key, 'salon-services-${brightness.name}');
      await chooseTime(t);
      await reveal(t, 'time-page', 'slot-16:00');
      await tapKey(t, 'slot-16:00');
      await tapKey(t, 'booking-book');
      await shotOf(t, key, 'confirm-${brightness.name}');
    });
  }
}
