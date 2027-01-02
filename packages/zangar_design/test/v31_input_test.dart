import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('fields and toggle rows at 200 % text, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var on = false, picked = 0;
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
                ZV31Input(
                  label: 'Адрес',
                  hint: 'Введите адрес',
                  icon: ZV31Glyph.info,
                  readOnly: true,
                  onTap: () => picked++,
                ),
                const ZV31Input(label: 'Комментарий', maxLines: 5, helper: 'Необязательно'),
                const ZV31Input(label: 'Телефон', errorText: 'Неверный номер'),
                const ZV31Input(label: 'Город', hint: 'Алматы', enabled: false),
                StatefulBuilder(
                  builder: (context, set) =>
                      ZV31ToggleRow(title: 'Уведомления', value: on, onChanged: (v) => set(() => on = v)),
                ),
                const ZV31ToggleRow(title: 'Всегда', subtitle: 'Нельзя выключить', value: true, onChanged: null),
              ],
            ),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(find.text('Неверный номер'), findsOneWidget);
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Уведомления'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Уведомления'));
      await tester.pumpAndSettle();
      expect((picked, on), (1, true));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
