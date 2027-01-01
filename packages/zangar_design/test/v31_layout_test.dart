import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

const _title = 'Комиссия площадки за месяц';
const _value = 'от 125 000 – 180 000 ₸';

Future<void> _pump(WidgetTester tester, double width, double scale, Widget child) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: zangarV31Theme(ZV31Family.client, Brightness.light),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child),
      ),
    ),
  );
}

void main() {
  for (final (width, scale) in [(320.0, 2.0), (360.0, 2.0), (390.0, 1.0)]) {
    testWidgets('list row keeps a long trailing value at $width dp and text $scale', (tester) async {
      await _pump(tester, width, scale, ZV31ListRow(title: _title, trailing: _value, onTap: () {}));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text(_title)).width, greaterThan(width / 3));
    });
  }

  testWidgets('a short trailing value stays beside the title', (tester) async {
    await _pump(tester, 390, 1, const ZV31ListRow(title: 'Язык', trailing: 'RU'));
    expect(tester.getTopLeft(find.text('RU')).dx, greaterThan(tester.getTopRight(find.text('Язык')).dx));
  });

  testWidgets('row and order card work under IntrinsicHeight', (tester) async {
    await _pump(
      tester,
      320,
      2,
      IntrinsicHeight(
        child: Column(
          children: [
            const ZV31ListRow(title: _title, trailing: _value),
            ZV31OrderCard(title: _title, price: _value),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('category tile never breaks a word at 320 dp and text 2.0', (tester) async {
    await _pump(
      tester,
      320,
      2,
      SizedBox(
        width: 88,
        child: ZCategoryTile(iconKey: null, title: 'Электроприборы', onTap: () {}),
      ),
    );
    expect(tester.takeException(), isNull);
    final paragraph = tester.renderObject<RenderParagraph>(find.text('Электроприборы'));
    final lines = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 14));
    expect(lines.map((box) => box.top).toSet(), hasLength(1));
    expect(tester.getRect(find.text('Электроприборы')).width, lessThanOrEqualTo(88));
  });

  testWidgets('chip paints its ink above a coloured box behind it', (tester) async {
    await _pump(
      tester,
      390,
      1,
      ColoredBox(
        color: Colors.black,
        child: ZV31Chip(label: 'Все', onTap: () {}),
      ),
    );
    final material = Material.of(tester.element(find.byType(Ink)));
    expect(find.descendant(of: find.byType(ZV31Chip), matching: find.byType(Material)), findsOneWidget);
    expect(material, Material.of(tester.element(find.text('Все'))));
    expect(material.color, isNull);
  });
}
