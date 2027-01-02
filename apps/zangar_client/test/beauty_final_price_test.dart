import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/strings.dart';

import 'beauty_fakes.dart';
import 'beauty_test.dart' show start, tapKey;

Map<String, dynamic> _visit({String status = 'in_progress', String? finalStatus = 'proposed', int amount = 7000}) => appointment(status: status)
  ..['priceType'] = 'from'
  ..['priceFromTenge'] = 5000
  ..['finalPriceTenge'] = finalStatus == null ? null : amount
  ..['finalPriceStatus'] = finalStatus;

const _answers = '/consumer/appointments/a1/final-price';

void main() {
  Future<void> open(WidgetTester t, FakeBeauty beauty, {bool completed = false}) async {
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    if (completed) await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'beauty-order-a1');
  }

  String price(WidgetTester t) => t.widget<Text>(find.byKey(const Key('appointment-price'), skipOffstage: false)).data!.replaceAll('\u00a0', ' ');

  testWidgets('accepting the proposed amount makes it the price', (t) async {
    final beauty = FakeBeauty()..appointments = [_visit()];
    await open(t, beauty);
    expect(find.byKey(const Key('final-price-waiting')), findsOneWidget);
    await tapKey(t, 'final-price-accept');
    expect(beauty.count('POST', '$_answers/accept'), 1);
    expect(beauty.bodies, contains(equals({'amountTenge': 7000})));
    expect(find.byKey(const Key('final-price-accept')), findsNothing);
    expect(price(t), contains('7'));
    expect(price(t), isNot(contains('от')));
  });

  testWidgets('declining keeps the booked minimum and says so', (t) async {
    final beauty = FakeBeauty()..appointments = [_visit()];
    await open(t, beauty);
    await tapKey(t, 'final-price-decline');
    expect(beauty.count('POST', '$_answers/decline'), 1);
    expect(find.byKey(const Key('final-price-declined'), skipOffstage: false), findsOneWidget);
    expect(find.byKey(const Key('final-price-accept')), findsNothing);
    expect(price(t), contains('5'));
  });

  testWidgets('a changed proposal is refused and the new amount is read', (t) async {
    final beauty = FakeBeauty()..appointments = [_visit()];
    beauty.failures['POST $_answers/accept'] = 'price_changed';
    await open(t, beauty);
    beauty.appointments = [_visit(amount: 9000)];
    await tapKey(t, 'final-price-accept');
    await t.pumpAndSettle();
    expect(find.textContaining('Сумма изменилась'), findsOneWidget);
    expect(t.widget<Text>(find.descendant(of: find.byKey(const Key('final-price-accept')), matching: find.byType(Text))).data, contains('9'));
  });

  testWidgets('a completed visit asks nothing and keeps the booked price', (t) async {
    final beauty = FakeBeauty()..appointments = [_visit(status: 'completed')];
    await open(t, beauty, completed: true);
    expect(find.byKey(const Key('final-price-waiting')), findsNothing);
    expect(find.byKey(const Key('final-price-accept')), findsNothing);
    expect(price(t), isNot(contains('от')));
    expect(price(t), contains('5'));
  });

  test('every price notification has its own words', () {
    for (final lang in ['ru', 'kk', 'en']) {
      final s = Strings(lang);
      for (final key in ['beNoticePriceProposed', 'beNoticePriceAccepted', 'beNoticePriceDeclined', 'beFromNote']) {
        expect(s[key], isNot(key));
      }
    }
  });
}
