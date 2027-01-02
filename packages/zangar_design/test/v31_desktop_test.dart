import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('menu, side panel and table cells, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final log = <String>[];
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.work, brightness),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ZV31Menu<String>(
                    items: const [
                      ZV31MenuItem(value: 'a', label: 'Все'),
                      ZV31MenuItem(value: 'b', label: 'Новые', key: Key('status-b')),
                    ],
                    selected: 'a',
                    onSelected: log.add,
                    trigger: (context, toggle) => TextButton(onPressed: toggle, child: const Text('Статус')),
                  ),
                  const ZV31TableCell('Клиент', type: ZV31CellType.head),
                  const ZV31TableCell('Айгерим', type: ZV31CellType.twoLine, sub: 'Алматы'),
                  ZV31TableCell('Открыть', type: ZV31CellType.action, onTap: () => log.add('open')),
                  TextButton(
                    onPressed: () => showZV31SidePanel<void>(
                      context,
                      barrierLabel: 'Закрыть',
                      builder: (context) => ZV31SidePanel(
                        title: 'Заказ',
                        subtitle: 'Алматы',
                        closeLabel: 'Закрыть панель',
                        onClose: () => Navigator.pop(context),
                        footer: TextButton(onPressed: () {}, child: const Text('Действие')),
                        child: const Text('Детали'),
                      ),
                    ),
                    child: const Text('Панель'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Статус'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.byKey(const Key('status-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Открыть'));
      expect(log, ['b', 'open']);
      await tester.tap(find.text('Панель'));
      await tester.pumpAndSettle();
      expect(find.text('Детали'), findsOneWidget);
      expect(find.text('Действие'), findsOneWidget);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Детали'), findsNothing);
      await tester.tap(find.text('Панель'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Закрыть панель'));
      await tester.pumpAndSettle();
      expect(find.text('Детали'), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
