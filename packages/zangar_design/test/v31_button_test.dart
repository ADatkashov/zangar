import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('button styles and action bar at 200 % text, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final log = <ZV31ButtonStyle>[];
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
              children: [
                for (final style in ZV31ButtonStyle.values)
                  ZV31Button(label: style.name, style: style, medium: true, onPressed: () => log.add(style)),
                const ZV31Button(label: 'busy', loading: true, onPressed: null),
              ],
            ),
            bottomNavigationBar: ZV31ActionBar(
              primary: ZV31Button(label: 'Принять заказ', onPressed: () {}),
              secondary: ZV31Button(label: 'Отклонить', style: ZV31ButtonStyle.text, onPressed: () {}),
            ),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final style in ZV31ButtonStyle.values) {
        await tester.ensureVisible(find.text(style.name));
        await tester.pump();
        await tester.tap(find.text(style.name));
      }
      expect(log, ZV31ButtonStyle.values);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
