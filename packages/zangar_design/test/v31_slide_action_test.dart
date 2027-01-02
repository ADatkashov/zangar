import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  Future<List<int>> pump(WidgetTester tester, {double scale = 1, bool enabled = true}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.work, Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: ZV31SlideAction(
            label: 'Я на месте',
            tapLabel: 'Нажать вместо свайпа',
            cancelLabel: 'Отмена',
            onConfirmed: enabled ? () => calls.add(1) : null,
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('a drag to the end confirms, a short drag does not', (tester) async {
    final calls = await pump(tester);
    await tester.drag(find.byKey(const Key('slide-thumb')), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.drag(find.byKey(const Key('slide-action')), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(calls, [1]);
  });

  testWidgets('the alternative asks first; large text fits', (tester) async {
    final calls = await pump(tester, scale: 2);
    final semantics = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.byKey(const Key('slide-alternative')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const Key('slide-alternative')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slide-confirm')));
    await tester.pumpAndSettle();
    expect(calls, [1]);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('disabled does nothing', (tester) async {
    final calls = await pump(tester, enabled: false);
    await tester.drag(find.byKey(const Key('slide-action')), const Offset(300, 0));
    await tester.tap(find.byKey(const Key('slide-alternative')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.byKey(const Key('slide-confirm')), findsNothing);
  });
}
