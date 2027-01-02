import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {ThemeData? theme}) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? zangarV31Theme(ZV31Family.client, Brightness.light),
      home: Scaffold(body: child),
    ),
  );

  testWidgets('an empty state is the V3.1 state under the V3.1 theme', (tester) async {
    var taps = 0;
    await pump(tester, ZEmptyState(title: 'Empty', actionLabel: 'Add', onAction: () => taps++));
    expect(find.byType(ZV31State), findsOneWidget);
    expect(find.byType(Icon), findsNothing, reason: 'no Material icon');
    await tester.tap(find.text('Add'));
    expect(taps, 1);
  });

  testWidgets('error and offline states are the V3.1 states with an outlined retry', (tester) async {
    var retried = 0;
    for (final state in [
      ZErrorState(title: 'Error', retryLabel: 'Retry', onRetry: () => retried++),
      ZOfflineState(title: 'Offline', retryLabel: 'Retry', onRetry: () => retried++),
    ]) {
      await pump(tester, state);
      expect(find.byType(ZV31State), findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);
      await tester.tap(find.text('Retry'));
    }
    expect(retried, 2);
  });

  testWidgets('an icon the V3.1 set lacks, and the old theme, keep the old view', (tester) async {
    await pump(tester, const ZStateView(icon: Icons.rule, title: 'x'));
    expect(find.byType(ZV31State), findsNothing);
    await pump(tester, const ZEmptyState(title: 'x'), theme: ThemeData());
    await tester.pumpAndSettle();
    expect(find.byType(ZV31State), findsNothing);
  });

  testWidgets('a card takes the V3.1 radius', (tester) async {
    await pump(tester, const ZCard(child: Text('x')));
    final shape = tester
        .widget<Material>(find.ancestor(of: find.text('x'), matching: find.byType(Material)).first)
        .shape;
    expect((shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(22));
  });
}
