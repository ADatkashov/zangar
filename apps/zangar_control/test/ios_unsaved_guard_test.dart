import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/unsaved_guard.dart';

Future<void> _openEditor(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<bool>(
          builder: (_) => const UnsavedChangesGuard(child: Scaffold(body: Column(children: [TextField(), Text('editor')]))),
        )),
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _swipeBack(WidgetTester tester) async {
  await tester.dragFrom(const Offset(5, 300), const Offset(600, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a clean editor closes with the iOS swipe', (tester) async {
    await _openEditor(tester);
    await _swipeBack(tester);
    expect(find.text('editor'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a dirty editor is not swiped away', (tester) async {
    await _openEditor(tester);
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'x');
    await tester.pumpAndSettle();
    await _swipeBack(tester);
    expect(find.text('editor'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
