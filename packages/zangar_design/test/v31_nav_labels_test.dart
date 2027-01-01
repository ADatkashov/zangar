import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  for (final work in [false, true]) {
    testWidgets('a long tab label stays one word on a 320 dp phone at text 2.0 (work: $work)', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const items = [
        ZV31NavItem(ZV31Glyph.home, 'Басты'),
        ZV31NavItem(ZV31Glyph.grid, 'Қызметтер'),
        ZV31NavItem(ZV31Glyph.list, 'Тапсырыстар'),
        ZV31NavItem(ZV31Glyph.user, 'Профиль'),
      ];
      final bar = work
          ? ZV31NavBar.work(items: items, index: 0, onSelected: (_) {})
          : ZV31NavBar(items: items, index: 0, onSelected: (_) {});
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.client, Brightness.light),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(2)),
            child: Scaffold(bottomNavigationBar: bar),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final item in items) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(item.label));
        final lines = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: item.label.length));
        expect(lines.map((b) => b.top).toSet(), hasLength(1), reason: item.label);
      }
    });
  }
}
