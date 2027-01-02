import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';
import 'checkout_steps.dart';
import 'support/shot.dart';

/// Opt-in captures of the checkout against V3.1 "05 checkout" (127:103356). Test data only.
void main() {
  testWidgets('v31 checkout captures', skip: !shotsEnabled, (t) async {
    await t.runAsync(loadShotFonts);
    final key = GlobalKey();
    final b = FakeBackend(services: [electrician]);
    final map = FakeMapHandle();
    await signedIn(t, b, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: map.builder, wrap: (app) => RepaintBoundary(key: key, child: app));
    phoneChrome(t);
    await pause(t);

    Future<void> shot(String name) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await shotOf(t, key, name);
    }

    await openCheckout(t);
    await shot('details-empty');
    await pickSlot(t);
    await openDescription(t);
    await t.enterText(find.byKey(const Key('checkout-description')), 'Не работает розетка на кухне.');
    await tapKey(t, 'add-photo');
    await tapKey(t, 'photo-gallery');
    await shot('description');
    await tapKey(t, 'checkout-next');
    await shot('details-filled');
    await t.ensureVisible(find.byKey(const Key('materials-row')));
    await shot('details-scrolled');
    await openAddress(t);
    await shot('address-empty');
    await typeAddress(t, 'Абая 1');
    await shot('address-search');
    await tapKey(t, 'result-0');
    await shot('address-filled');
    await tapKey(t, 'checkout-next');
    await t.drag(find.byKey(const Key('checkout-details')), const Offset(0, 3000));
    await pause(t);
    await shot('ready');
    await tapKey(t, 'checkout-next');
    await shot('placed');
  });
}
