import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('rating and rating input at 320 px and 200 % text, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final log = <int>[];
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.client, brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const ZV31Rating(value: '4,9', count: '· 126 отзывов', semanticLabel: 'Рейтинг'),
                ZV31RatingInput(value: 4, onChanged: log.add, labelFor: (stars) => 'Оценка $stars из 5'),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Оценка 5 из 5'));
      expect(log, [5]);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }
}
