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
      ZV31Search(
        hint: 'Не істеу керек?',
        clearLabel: 'Тазалау',
        filterLabel: 'Сүзгі',
        onFilter: () => log('filter'),
        onChanged: (v) => log('search $v'),
      ),
      ZV31Segmented(segments: const {1: 'Күн', 2: 'Апта', 3: 'Ай'}, selected: 1, onSelected: (v) => log('seg $v')),
      for (final tone in ZV31Tone.values) Align(child: ZV31StatusTag('Тағайындалды', tone: tone)),
      const Row(
        children: [
          ZV31Avatar(initials: 'ЕС'),
          ZV31Avatar(initials: 'ЕС', size: 56),
        ],
      ),
      Align(
        child: ZV31ServiceCard(
          title: 'Жалпы тазалау',
          price: '12 000 ₸ бастап',
          rating: '4,9',
          onTap: () => log('service'),
        ),
      ),
      ZV31OrderCard(
        title: 'Араластырғышты ауыстыру',
        status: const ZV31StatusTag('Тағайындалды', tone: ZV31Tone.info),
        time: 'Бүгін, 14:00',
        price: '8 000 ₸',
        meta: 'Абай к-сі, 24',
        actions: [
          OutlinedButton(onPressed: () {}, child: const Text('Бас тарту')),
          FilledButton(onPressed: () => log('accept'), child: const Text('Қабылдау')),
        ],
      ),
      ZV31PriceBar(
        title: 'Бүгін, 14:00',
        meta: '8 000 ₸ бастап',
        action: 'Тапсырыс беру',
        onPressed: () => log('order'),
      ),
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
      // A single line, such as minus, has no height.
      expect(bounds.longestSide, greaterThan(0), reason: glyph.name);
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
        tester.view.physicalSize = const Size(320, 4000);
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

  testWidgets('search clears, the segmented switch and the price bar call back', (tester) async {
    final calls = <String>[];
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.client, Brightness.light),
        home: _screen(log: calls.add),
      ),
    );
    expect(find.byTooltip('Тазалау'), findsNothing);
    await tester.enterText(find.byType(TextField), 'кран');
    await tester.pump();
    await tester.tap(find.byTooltip('Тазалау'));
    await tester.tap(find.byTooltip('Сүзгі'));
    await tester.tap(find.text('Апта'));
    await tester.tap(find.text('Қабылдау'));
    await tester.tap(find.text('Тапсырыс беру'));
    expect(calls, ['search кран', 'search ', 'filter', 'seg 2', 'accept', 'order']);
  });

  testWidgets('tab keys, rows without chevron or dividers, destructive rows', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.client, Brightness.light),
        home: Scaffold(
          bottomNavigationBar: ZV31NavBar(
            index: 0,
            onSelected: calls.add,
            items: const [
              ZV31NavItem(ZV31Glyph.home, 'a'),
              ZV31NavItem(ZV31Glyph.user, 'b', key: Key('tab-b')),
            ],
          ),
          body: ZV31ListGroup(
            dividers: false,
            children: [
              ZV31ListRow(title: 'x', destructive: true, showChevron: false, onTap: () {}),
              const ZV31ListRow(title: 'y'),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('tab-b')));
    expect(calls, [1]);
    expect(find.byType(Divider), findsNothing);
    final row = find.widgetWithText(ZV31ListRow, 'x');
    expect(find.descendant(of: row, matching: find.byType(ZV31Icon)), findsNothing);
    expect(tester.widget<Text>(find.text('x')).style!.color, ZV31.clientLight.dangerFg);
  });

  testWidgets('tabs, back, chip and rows call back; the active tab is announced as selected', (tester) async {
    final calls = <String>[];
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
