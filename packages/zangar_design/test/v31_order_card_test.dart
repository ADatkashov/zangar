import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

const _title = 'Замена смесителя на кухне';
const _price = 'от 125 000 – 180 000 ₸';

void main() {
  for (final (width, scale) in [(320.0, 2.0), (360.0, 2.0), (390.0, 1.0)]) {
    testWidgets('order card keeps title and price at $width dp and text $scale', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.client, Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ZV31OrderCard(title: _title, price: _price),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text(_title)).width, greaterThan(width / 3));
      expect(tester.getSize(find.text(_price)).width, lessThanOrEqualTo(width - 40 - 32));
    });
  }

  testWidgets('a short price stays beside the title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.client, Brightness.light),
        home: Scaffold(
          body: ZV31OrderCard(title: _title, price: '6 100 ₸'),
        ),
      ),
    );
    expect(tester.getTopLeft(find.text('6 100 ₸')).dy, tester.getTopLeft(find.text(_title)).dy);
  });
}
