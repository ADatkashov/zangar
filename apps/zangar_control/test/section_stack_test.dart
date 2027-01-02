import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/nested_body.dart';
import 'package:zangar_control/shell/section_stack.dart';

class _Counter extends StatefulWidget {
  const _Counter(this.label);
  final String label;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;
  @override
  Widget build(BuildContext context) => TextButton(
    key: Key('btn-${widget.label}'),
    onPressed: () => setState(() => taps++),
    child: Text('${widget.label}:$taps'),
  );
}

void main() {
  Widget host(int current, DateTime Function() now) => MaterialApp(
    home: SectionStack(
      current: current,
      count: 3,
      now: now,
      build: (i) => _Counter('s$i'),
    ),
  );

  testWidgets('keeps state of a visited section when switching away and back', (
    tester,
  ) async {
    var t = DateTime(2026, 1, 1);
    await tester.pumpWidget(host(0, () => t));
    await tester.tap(find.byKey(const Key('btn-s0')));
    await tester.pump();
    expect(find.text('s0:1'), findsOneWidget);
    await tester.pumpWidget(host(1, () => t));
    expect(find.text('s0:1', skipOffstage: true), findsNothing);
    await tester.pumpWidget(host(0, () => t));
    expect(find.text('s0:1'), findsOneWidget);
  });

  testWidgets('does not build sections that were never opened', (tester) async {
    await tester.pumpWidget(host(0, DateTime.now));
    expect(find.byKey(const Key('btn-s2'), skipOffstage: false), findsNothing);
  });

  testWidgets('rebuilds a section left for longer than maxAge', (tester) async {
    var t = DateTime(2026, 1, 1);
    await tester.pumpWidget(host(0, () => t));
    await tester.tap(find.byKey(const Key('btn-s0')));
    await tester.pump();
    await tester.pumpWidget(host(1, () => t));
    t = t.add(const Duration(minutes: 5));
    await tester.pumpWidget(host(0, () => t));
    expect(find.text('s0:0'), findsOneWidget);
  });

  testWidgets('a rebuilt section still reports the pages pushed over it', (
    tester,
  ) async {
    var t = DateTime(2026, 1, 1);
    final keys = <int, GlobalKey<NavigatorState>>{};
    final detail = ValueNotifier(NestedPage.none);
    final hidden = ValueNotifier(NestedPage.none);
    addTearDown(detail.dispose);
    addTearDown(hidden.dispose);
    Widget host(int current) => MaterialApp(
      home: SectionStack(
        current: current,
        count: 2,
        now: () => t,
        navigatorKey: (i) => keys.putIfAbsent(i, GlobalKey<NavigatorState>.new),
        detail: (i) => i == 0 ? detail : hidden,
        onExpired: keys.remove,
        build: (i) => _Counter('s$i'),
      ),
    );
    await tester.pumpWidget(host(0));
    await tester.pumpWidget(host(1));
    t = t.add(const Duration(minutes: 5));
    await tester.pumpWidget(host(0));
    keys[0]!.currentState!.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ownTabsRoute),
        builder: (_) => const Text('page'),
      ),
    );
    await tester.pumpAndSettle();
    expect(detail.value, NestedPage.ownTabs);
  });

  testWidgets('a navigator moved by a layout change keeps its open pages and content', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    final detail = ValueNotifier(NestedPage.none);
    addTearDown(detail.dispose);
    Widget host(bool wide, String text) {
      final body = NestedBody(
        navigatorKey: key,
        detail: detail,
        child: Text(text),
      );
      return MaterialApp(home: wide ? Row(children: [Expanded(child: body)]) : body);
    }

    await tester.pumpWidget(host(false, 'before'));
    key.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('page')),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(true, 'after'));
    await tester.pumpAndSettle();
    expect(detail.value, NestedPage.pushed);
    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(detail.value, NestedPage.none);
    expect(find.text('after'), findsOneWidget);
  });
}

