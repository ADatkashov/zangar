import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _screen({required void Function(String) log}) => Scaffold(
  bottomNavigationBar: ZV31NavBar(
    index: 1,
    onSelected: (i) => log('tab $i'),
    items: const [
      ZV31NavItem(ZV31Glyph.home, 'Басты бет'),
      ZV31NavItem(ZV31Glyph.search, 'Іздеу'),
      ZV31NavItem(ZV31Glyph.list, 'Тапсырыстар'),
      ZV31NavItem(ZV31Glyph.user, 'Профиль'),
    ],
  ),
  body: ListView(
    children: [
      ZV31AppBar.root(
        title: 'Бүгін',
        chip: 'Үй және жөндеу',
        onChip: () => log('chip'),
        actions: [ZV31IconButton(glyph: ZV31Glyph.bell, label: 'Хабарламалар', badge: true, onPressed: () {})],
      ),
      ZV31AppBar.back(title: 'Мекенжайлар', backLabel: 'Артқа', onBack: () => log('back')),
      Padding(
        padding: const EdgeInsets.all(20),
        child: ZV31ListGroup(
          children: [
            ZV31ListRow(
              title: 'Үй',
              subtitle: 'Абай көшесі, 24, 18-пәтер',
              icon: ZV31Glyph.mapPin,
              onTap: () => log('row'),
            ),
            const ZV31ListRow(title: 'Жұмыс', trailing: '6 100 ₸'),
          ],
        ),
      ),
    ],
  ),
);

void main() {
  test('every glyph parses into a path inside the 24 grid', () {
    for (final glyph in ZV31Glyph.values) {
      final bounds = glyph.path.getBounds();
      expect(bounds.isEmpty, isFalse, reason: glyph.name);
      expect(
        bounds.left >= 0 && bounds.top >= 0 && bounds.right <= 24 && bounds.bottom <= 24,
        isTrue,
        reason: glyph.name,
      );
    }
  });

  for (final family in ZV31Family.values) {
    for (final brightness in Brightness.values) {
      testWidgets('${family.name} ${brightness.name}: no overflow at 320 px and 200 % text, targets and labels', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: zangarV31Theme(family, brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: _screen(log: (_) {}),
            ),
          );
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        }
        semantics.dispose();
      });
    }
  }

  testWidgets('tabs, back, chip and rows call back; the active tab is announced as selected', (tester) async {
    final calls = <String>[];
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.client, Brightness.light),
        home: _screen(log: calls.add),
      ),
    );
    expect(tester.getSemantics(find.text('Іздеу')), isSemantics(isSelected: true, isButton: true));
    await tester.tap(find.text('Тапсырыстар'));
    await tester.tap(find.byTooltip('Артқа'));
    await tester.tap(find.text('Үй және жөндеу'));
    await tester.tap(find.text('Үй'));
    expect(calls, ['tab 2', 'back', 'chip', 'row']);
    // A row that cannot be tapped shows no chevron.
    expect(
      find.descendant(of: find.widgetWithText(ZV31ListRow, 'Жұмыс'), matching: find.byType(ZV31Icon)),
      findsNothing,
    );
    semantics.dispose();
  });
}
