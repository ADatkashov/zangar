import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'order_fixtures.dart' show FakeApi, pump;

/// Android Back / iOS swipe: a non-home tab returns to Home first; only Home may leave the app.
void main() {
  testWidgets('Back from any non-home tab returns to Home and never exits', (t) async {
    await pump(t, FakeApi([]), openQueue: false);
    for (final tab in ['tab-queue', 'tab-services', 'tab-team', 'tab-profile']) {
      await t.tap(find.byKey(Key(tab)));
      await t.pumpAndSettle();
      // handlePopRoute returns true when the app consumed Back (false = would exit the app)
      expect(await t.binding.handlePopRoute(), isTrue, reason: '$tab: Back must be consumed');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tab-body-queue')), findsNothing);
      expect(find.byKey(const Key('tab-body-services')), findsNothing);
      expect(find.byKey(const Key('tab-body-team')), findsNothing);
    }
  });
}
