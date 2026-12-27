import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  testWidgets('a section header is one height with and without the All action', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const ZSectionHeader(key: Key('plain'), title: 'Masters'),
          ZSectionHeader(key: const Key('action'), title: 'Popular', action: 'All', onAction: () {}),
        ]),
      ),
    ));
    expect(tester.getSize(find.byKey(const Key('plain'))).height, tester.getSize(find.byKey(const Key('action'))).height);
  });
}
