import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_control/ui/support_queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support_test.dart' as sup show FakeSupport, request;
import 'ui_test.dart' as ui show FakeApi, dispute;

/// Design-fidelity regressions for slots 067/068/070/072 (ref 181, 019, 176, 177): phone layout, honest absences and
/// labels, in RU/KK/EN and in the dark theme. Real DEV captures are the lead's job after merge.
Future<void> _pump(
  WidgetTester t,
  Widget home, {
  String lang = 'ru',
  Size size = const Size(360, 780),
  double textScale = 1,
  bool dark = false,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  for (final (lang, title, all, types) in [
    ('ru', 'Список споров', 'Все споры (1)', 'Все типы'),
    ('kk', 'Даулар тізімі', 'Барлық даулар (1)', 'Барлық түрлер'),
    ('en', 'Disputes list', 'All disputes (1)', 'All types'),
  ]) {
    testWidgets(
      'disputes list phone ($lang, dark): title, all KPI tiles visible, filter labels',
      (t) async {
        await _pump(
          t,
          QueueScreen(api: ui.FakeApi([ui.dispute()])),
          lang: lang,
          dark: true,
        );
        expect(find.text(title), findsOneWidget);
        expect(find.text(all), findsOneWidget);
        expect(find.text(types), findsOneWidget);
        for (final k in ['total', 'open', 'resolved', 'rejected']) {
          final r = t.getRect(find.byKey(Key('kpi-dsp-$k')));
          expect(r.left, greaterThanOrEqualTo(0), reason: k);
          expect(r.right, lessThanOrEqualTo(360), reason: k);
        }
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'dispute detail: header, finance card with honest note, statements title, request-data focus',
    (t) async {
      final api = ui.FakeApi([ui.dispute()]);
      await _pump(t, QueueScreen(api: api), lang: 'en', textScale: 1.6);
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dispute-title')), findsOneWidget);
      expect(find.textContaining('Dispute #d1'), findsWidgets);
      await t.ensureVisible(find.byKey(const Key('dispute-finance')));
      expect(find.text('Financial data'), findsOneWidget);
      expect(
        find.textContaining('not part of the dispute data'),
        findsOneWidget,
      );
      expect(find.text("Parties' statements"), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('request-data')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('request-data')));
      await t.pumpAndSettle();
      final input = t.widget<TextField>(
        find.byKey(const Key('dispute-message-input')),
      );
      expect(input.focusNode!.hasFocus, isTrue);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'support list: all-categories chip and honest SLA/assignee absence note',
    (t) async {
      await _pump(
        t,
        SupportQueueScreen(api: sup.FakeSupport([sup.request()])),
        lang: 'en',
        dark: true,
      );
      await t.tap(find.byKey(const Key('sup-filters-toggle')));
      await t.pumpAndSettle();
      expect(find.text('All categories'), findsOneWidget);
      expect(find.byKey(const Key('support-sla-note')), findsOneWidget);
      expect(find.textContaining('not tracked yet'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
