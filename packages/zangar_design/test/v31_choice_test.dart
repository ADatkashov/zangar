import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('choice and master rows, icon buttons, day chips and time slots at 200 % text, ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final log = <String>[];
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
                ZV31ChoiceRow(title: 'Наличными', radio: true, selected: true, onTap: () => log.add('cash')),
                ZV31ChoiceRow(title: 'Согласен', selected: true, onTap: () => log.add('agree')),
                const ZV31ChoiceRow(title: 'Картой', subtitle: 'Пока недоступно', selected: false, onTap: null),
                ZV31MasterRow(
                  name: 'Ерлан Садыков',
                  initials: 'ЕС',
                  meta: 'Рейтинг 4,9',
                  selected: true,
                  onTap: () => log.add('master'),
                ),
                ZV31MasterRow(name: 'Аскар Ли', initials: 'АЛ', busyNote: 'Занят до 15:30', onTap: () => log.add('no')),
                for (final style in ZV31IconButtonStyle.values)
                  ZV31IconButton(
                    glyph: ZV31Glyph.close,
                    label: style.name,
                    style: style,
                    onPressed: () => log.add(style.name),
                  ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ZV31DayChip(weekday: 'Пн', day: '12', selected: true, onTap: () => log.add('day')),
                    const ZV31DayChip(weekday: 'Вт', day: '13', onTap: null),
                    ZV31TimeSlot(time: '14:00', onTap: () => log.add('slot')),
                    const ZV31TimeSlot(time: '15:00', onTap: null),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final label in [
        'Наличными',
        'Согласен',
        'Картой',
        'Ерлан Садыков',
        'Аскар Ли',
        '12',
        '13',
        '14:00',
        '15:00',
      ]) {
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
      }
      expect(log, ['cash', 'agree', 'master', 'day', 'slot']);
      for (final style in ZV31IconButtonStyle.values) {
        await tester.ensureVisible(find.byTooltip(style.name));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(style.name));
      }
      expect(log.sublist(5), ['plain', 'tonal', 'onImage']);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
