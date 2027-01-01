import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _app(Widget home, {Brightness brightness = Brightness.light, double scale = 1}) => MaterialApp(
  theme: zangarV31Theme(ZV31Family.client, brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(body: home),
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: states, skeleton and stage bar fit 320 px at 200 % text', (tester) async {
      tester.view.physicalSize = const Size(320, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        _app(
          brightness: brightness,
          scale: 2,
          SingleChildScrollView(
            child: Column(
              children: [
                ZV31State.empty(
                  title: 'Әзірге бос',
                  body: 'Тапсырыстар осында.',
                  action: 'Қызмет',
                  onAction: () => taps++,
                ),
                ZV31State.error(title: 'Жүктелмеді', action: 'Қайталау', onAction: () => taps++),
                const ZV31State.offline(title: 'Желі жоқ'),
                const ZV31State.noAccess(title: 'Рұқсат жоқ', body: 'Әкімшіге хабарласыңыз.'),
                const ZV31Skeleton(label: 'Жүктелуде'),
                const ZV31StageBar(stage: 2, caption: '5 кезеңнің 2-сі'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(find.bySemanticsLabel('Жүктелуде'), findsOneWidget);
      await tester.tap(find.text('Қызмет'));
      await tester.tap(find.text('Қайталау'));
      expect(taps, 2);
      semantics.dispose();
    });
  }

  testWidgets('the work tab bar marks the selected tab and fits 320 px at 200 % text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    int? picked;
    await tester.pumpWidget(
      _app(
        scale: 2,
        Align(
          alignment: Alignment.bottomCenter,
          child: ZV31NavBar.work(
            items: const [
              ZV31NavItem(ZV31Glyph.inbox, 'Сегодня'),
              ZV31NavItem(ZV31Glyph.list, 'Заказы'),
              ZV31NavItem(ZV31Glyph.calendar, 'График'),
              ZV31NavItem(ZV31Glyph.team, 'Команда'),
              ZV31NavItem(ZV31Glyph.store, 'Бизнес'),
            ],
            index: 0,
            onSelected: (i) => picked = i,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.text('График'));
    expect(picked, 2);
    semantics.dispose();
  });

  testWidgets('the dialog answers true for the action and false for back', (tester) async {
    bool? answer;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => answer = await ZV31Dialog.show(
              context,
              title: 'Отменить заказ?',
              body: 'Это действие нельзя отменить.',
              action: 'Отменить заказ',
              back: 'Назад',
              destructive: true,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    for (final (label, expected) in [('Отменить заказ', true), ('Назад', false)]) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(answer, expected);
    }
  });

  testWidgets('a sheet shows its header and closes from the close button', (tester) async {
    await tester.pumpWidget(
      _app(
        scale: 2,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showZV31Sheet<void>(
              context,
              header: const ZV31SheetHeader(
                title: 'Назначить мастера',
                subtitle: 'сегодня 14:00',
                closeLabel: 'Закрыть',
              ),
              children: (context) => [const Text('row')],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('row'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('row'), findsNothing);
  });
}
