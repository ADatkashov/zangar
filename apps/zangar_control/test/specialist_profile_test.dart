import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/business_specialists.dart';
import 'package:zangar_control/ui/people_v31.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;

Future<void> _pump(
  WidgetTester t,
  Size size, {
  ThemeMode mode = ThemeMode.light,
  String lang = 'en',
  FakePartners? api,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: mode,
      home: Scaffold(body: PeopleTheme(builder: (_) => BusinessSpecialists(partners: api ?? FakePartners(), orders: FakeOrders(), rowKey: 'specialist'))),
    ),
  );
  await t.pumpAndSettle();
}

/// A narrow window opens the profile from the row; a wide one selects it into the side panel first (frame 127:246568).
Future<void> _openProfile(WidgetTester t) async {
  await t.tap(find.byKey(const Key('specialist-sp1')));
  await t.pumpAndSettle();
  if (find.byKey(const Key('specialist-open')).evaluate().isEmpty) return;
  await t.tap(find.byKey(const Key('specialist-open')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'phone: all four counters stay inside the screen width',
    (t) async {
      await _pump(t, const Size(360, 780));
      for (final k in ['kpi-sp-total', 'kpi-sp-linked', 'kpi-sp-verified', 'kpi-sp-unverified']) {
        final r = t.getRect(find.byKey(Key(k)));
        expect(r.left, greaterThanOrEqualTo(0), reason: k);
        expect(r.right, lessThanOrEqualTo(360), reason: k);
      }
      expect(t.takeException(), isNull);
    },
  );

  for (final (lang, mode, width) in [
    ('ru', ThemeMode.light, 360.0),
    ('kk', ThemeMode.dark, 390.0),
    ('en', ThemeMode.dark, 1200.0),
  ]) {
    testWidgets(
      'profile hero, company and controls render ($lang, $mode, $width)',
      (t) async {
        await _pump(t, Size(width, 900), mode: mode, lang: lang);
        await _openProfile(t);
        expect(find.byKey(const Key('sp-hero')), findsOneWidget);
        expect(find.text('Жумабеков Айдос'), findsWidgets);
        // sp1 is checked already: the profile offers no verification.
        expect(find.byKey(const Key('sp-verify-sp1')), findsNothing);
        expect(find.byKey(const Key('sp-restrict-sp1')), findsOneWidget);
        // sp1 is already linked: no link form is offered.
        expect(find.byKey(const Key('sp-link-subject')), findsNothing);
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const Key('sp-back')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('specialist-sp1')), findsOneWidget);
      },
    );
  }

  testWidgets(
    'restriction switch calls the endpoint and the hero badge follows',
    (t) async {
      final api = FakePartners();
      await _pump(t, const Size(1200, 900), api: api);
      await _openProfile(t);
      expect(
        find.descendant(
          of: find.byKey(const Key('sp-hero')),
          matching: find.text('Restricted'),
        ),
        findsNothing,
      );
      await t.tap(find.byKey(const Key('sp-restrict-sp1')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('trust-reason')), 'check');
      await t.pump();
      await t.tap(find.byKey(const Key('trust-confirm')));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('sp-hero')),
          matching: find.text('Restricted'),
        ),
        findsOneWidget,
      );
    },
  );
}
