import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ops_screens_test.dart' show FakeCases;
import 'ui_test.dart' show FakeApi;

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('disputes: server counts and filters', (t) async {
    t.view.physicalSize = const Size(800, 2800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final cases = FakeCases();
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: QueueScreen(api: FakeApi([]), cases: cases),
      ),
    );
    await t.pumpAndSettle();
    // The phone opens on the open queue, oldest first (Figma 127:245769).
    expect(cases.queries.last, ('open', null, true));
    await _tap(t, 'seg-menu');
    expect(find.textContaining('Все споры (14)'), findsOneWidget);
    await _tap(t, 'seg-all');
    // The frame draws the two chips alone: no sheet with search, period, order or export.
    expect(find.byKey(const Key('queue-more')), findsNothing);
    await _tap(t, 'seg-menu');
    await _tap(t, 'seg-resolved');
    // A closed status draws the history chips and filters (Figma 127:249290), newest first.
    for (final key in ['seg-open', 'seg-resolved', 'seg-rejected', 'seg-cancelled', 'ops-period', 'disputes-reason-menu']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    await _tap(t, 'disputes-reason-menu');
    await _tap(t, 'disputes-reason-quality');
    expect(cases.queries.last, ('resolved', 'quality', false));
    expect(t.takeException(), isNull);
  });
}
