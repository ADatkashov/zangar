import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/beauty/beauty_kit.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/order_presentation.dart';
import 'package:zangar_business/ui/reviews_screen.dart';
import 'package:zangar_business/ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart';

Widget _app(Widget home) => MaterialApp(theme: zangarLightTheme(), locale: const Locale('en'), supportedLocales: const [Locale('en')], home: home);

void main() {
  testWidgets('the decision countdown ticks on screen', (tester) async {
    final deadline = CityTime.now().add(const Duration(minutes: 10));
    await tester.pumpWidget(_app(Scaffold(body: DecisionDeadlineLabel(deadline: deadline))));
    String label() => tester.widget<Text>(find.byType(Text)).data!;
    final first = label();
    // The label follows the wall clock, so real time has to pass before the timer fires.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
    await tester.pump(const Duration(seconds: 1));
    expect(label(), isNot(first));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unreadable Beauty answer ends in an error state, not an endless skeleton', (tester) async {
    await tester.pumpWidget(_app(Scaffold(
      body: BeautyLoad<int>(load: () async => throw const FormatException('bad'), builder: (_, _, _) => const Text('data')),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isA<FormatException>());
    expect(find.byKey(const Key('beauty-loading')), findsNothing);
    expect(find.byType(ZErrorState), findsOneWidget);
  });

  testWidgets('reviews that could not be read are reported, not dropped silently', (tester) async {
    final api = FakeApi([order(OrderStatus.completed), order(OrderStatus.completed, id: 'o2')])
      ..feedbackData = OrderFeedback(review: OrderReview(rating: 5, comment: 'Fine', createdAt: DateTime(2026, 12, 1)))
      ..feedbackFailIds.add('o2');
    await tester.pumpWidget(_app(ReviewsScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reviews-partial')), findsOneWidget);
    expect(find.text('Fine'), findsOneWidget);

    api.feedbackFailIds.clear();
    await tester.tap(find.byKey(const Key('reviews-partial')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reviews-partial')), findsNothing);
  });
  testWidgets('a retry after a failed refresh with no reviews never flashes the empty state', (tester) async {
    final api = FakeApi([order(OrderStatus.completed)])..feedbackFailIds.add('o1');
    await tester.pumpWidget(_app(ReviewsScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reviews-error')), findsOneWidget);

    await tester.tap(find.text(Strings('en')['retry']));
    await tester.pump();
    expect(find.byKey(const Key('reviews-empty')), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reviews-error')), findsOneWidget);
  });
}
