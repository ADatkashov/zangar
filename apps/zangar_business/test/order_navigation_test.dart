import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/order_fixture.dart';
import 'order_fixtures.dart' show FakeApi, pump;

void main() {
  testWidgets(
    'ref 17: pending card opens the incoming-order screen; accept confirms on the server',
    (t) async {
      final api = FakeApi([
        namedOrder(
          OrderStatus.pending,
          'in1',
          'Сантехник',
          number: 'Z-100050',
          priceType: 'fixed',
          priceFrom: 18000,
          decisionDeadline: CityTime.now().add(const Duration(minutes: 24)),
          customerName: 'Айгерим Н.',
        ),
      ]);
      await pump(t, api, size: const Size(400, 1400));
      await t.tap(find.text('Сантехник'));
      await t.pumpAndSettle();
      // ref-17 composition: decision header, countdown chip, masked customer, accept/decline
      expect(find.byKey(const Key('incoming-deadline')), findsOneWidget);
      expect(find.byKey(const Key('incoming-when')), findsOneWidget);
      expect(
        find.byKey(const Key('incoming-note')),
        findsNothing,
      ); // namedOrder carries no note
      expect(find.text('Новый заказ'), findsWidgets);
      expect(find.text('Требуется ваше решение'), findsOneWidget);
      expect(find.text('№Z-100050'), findsOneWidget);
      expect(find.text('18 000 ₸'), findsOneWidget);
      expect(find.text('Айгерим Н.'), findsWidgets);
      expect(find.byKey(const Key('incoming-call')), findsOneWidget);
      expect(find.byKey(const Key('incoming-accept')), findsOneWidget);
      expect(find.byKey(const Key('incoming-decline')), findsOneWidget);
      await t.tap(find.byKey(const Key('incoming-bell')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
      expect(await t.binding.handlePopRoute(), isTrue);
      await t.pumpAndSettle();
      expect(find.text('№Z-100050'), findsOneWidget);
      final impacts = <Object?>[];
      ZHaptics.resetForTest();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') impacts.add(call.arguments);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await t.tap(find.byKey(const Key('incoming-accept')));
      await t.pumpAndSettle();
      expect(api.calls, contains('confirm:in1'));
      expect(impacts.where((v) => v == 'HapticFeedbackType.mediumImpact'), hasLength(1));
      // back in the queue the order is confirmed (assign button appears)
      expect(find.byKey(const Key('queue-assign-in1')), findsOneWidget);
    },
  );
}
