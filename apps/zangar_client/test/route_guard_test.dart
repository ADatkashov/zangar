import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/route_guard.dart';

void main() {
  testWidgets('pushOnce does not stack the same named route twice, but allows a different one', (t) async {
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: key, home: const Scaffold(body: Text('home'))));
    Widget page(String text) => Scaffold(body: Text(text));
    expect(pushOnce(key.currentState!, 'push:order:1', (_) => page('order 1')), isTrue);
    await t.pumpAndSettle();
    expect(pushOnce(key.currentState!, 'push:order:1', (_) => page('order 1')), isFalse);
    await t.pumpAndSettle();
    expect(pushOnce(key.currentState!, 'push:order:2', (_) => page('order 2')), isTrue);
    await t.pumpAndSettle();
    expect(find.text('order 2'), findsOneWidget);
    key.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.text('order 1'), findsOneWidget);
    key.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
