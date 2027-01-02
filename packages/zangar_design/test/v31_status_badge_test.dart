import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  testWidgets('under the V3.1 theme a status badge is the V3.1 status tag, and keeps its label', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final kind in ZStatusKind.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: zangarV31Theme(ZV31Family.work, Brightness.light),
          home: Scaffold(
            body: Center(
              child: ZStatusBadge(kind: kind, label: kind.name),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ZV31StatusTag), findsOneWidget, reason: kind.name);
      expect(find.byType(Icon), findsNothing, reason: 'no Material icon: ${kind.name}');
      expect(find.bySemanticsLabel(kind.name), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('without the V3.1 theme the badge is unchanged', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ZStatusBadge(kind: ZStatusKind.pending, label: 'x'),
        ),
      ),
    );
    expect(find.byType(ZV31StatusTag), findsNothing);
  });
}
