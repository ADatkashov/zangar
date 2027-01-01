import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('chips and summary lines at 200 % text, ${brightness.name}', (tester) async {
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
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ZV31Chip(label: 'Все', count: 3, selected: true, onTap: () => log.add('chip')),
                    const ZV31Chip(label: 'Нет'),
                    ZV31FilterChip(label: 'Статус', onTap: () => log.add('pick')),
                    ZV31FilterChip(
                      label: 'Статус',
                      value: 'Открыт',
                      clearLabel: 'Сбросить',
                      onTap: () => log.add('pick2'),
                      onClear: () => log.add('clear'),
                    ),
                  ],
                ),
                const ZV31SummaryLine(label: 'Работа и материалы', value: '8 000 ₸'),
                const ZV31SummaryLine(label: 'Итого', value: '8 000 ₸', total: true),
                ZV31SummaryLine(label: 'Чек', value: 'Открыть', onTap: () => log.add('link')),
              ],
            ),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final label in ['Все', 'Нет', 'Статус', 'Статус: Открыт', 'Открыть']) {
        await tester.tap(find.text(label));
      }
      expect(log, ['chip', 'pick', 'clear', 'link']);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
