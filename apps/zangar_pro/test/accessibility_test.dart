import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/pro_status_pill.dart';
import 'package:zangar_pro/ui/support_screen.dart';

import 'support/capture_fixtures.dart';
import 'support/contrast.dart';
import 'support/fake_jobs.dart' as ui show job;

/// Accessibility checks of the Pro app (findings: design/verification/pro/ACCESSIBILITY.md).
/// Contrast uses the real zangar_design / Pro theme colours; semantics use ensureSemantics.
Future<void> _pump(WidgetTester t, Widget home, {bool dark = false}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = const Size(900, 1600);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  group('contrast (WCAG AA 4.5:1 body text)', () {
    // Token pairs below 4.5:1 that live in packages/zangar_design (read-only);
    // recorded as findings, not fixed here.
    const packageFindings = {
      'light muted on primaryContainer',
      'dark muted on primaryContainer',
      'dark danger on primaryContainer',
    };
    for (final dark in [false, true]) {
      final theme = dark ? proDarkTheme() : proLightTheme();
      final z = theme.extension<ZangarColors>()!;
      final mode = dark ? 'dark' : 'light';
      final surfaces = {
        'background': z.background,
        'card': z.card,
        'primaryContainer': z.primaryContainer,
      };
      final texts = {
        'ink': z.ink,
        'muted': z.muted,
        'primary': z.primary,
        'danger': z.danger,
      };
      for (final s in surfaces.entries) {
        for (final f in texts.entries) {
          final name = '$mode ${f.key} on ${s.key}';
          test(name, () {
            final r = contrast(f.value, s.value);
            if (packageFindings.contains(name)) {
              expect(r, lessThan(4.5), reason: 'finding resolved? update doc');
            } else {
              expect(r, greaterThanOrEqualTo(4.5), reason: '$name = $r');
            }
          });
        }
      }
      test('$mode on-colour pairs', () {
        expect(contrast(z.onPrimary, z.primary), greaterThanOrEqualTo(4.5));
        expect(contrast(z.onDanger, z.danger), greaterThanOrEqualTo(4.5));
        expect(
          contrast(z.onPrimaryContainer, z.primaryContainer),
          greaterThanOrEqualTo(4.5),
        );
        for (final st in [z.pending, z.confirmed, z.success, z.neutral]) {
          expect(contrast(st.fg, st.bg), greaterThanOrEqualTo(4.5));
        }
      });
    }

    for (final dark in [false, true]) {
      testWidgets('status pills ${dark ? 'dark' : 'light'}', (t) async {
        await _pump(
          t,
          Scaffold(
            body: Column(
              children: [
                for (final st in JobStatus.values)
                  ProStatusPill(status: st, label: st.name),
              ],
            ),
          ),
          dark: dark,
        );
        for (final st in JobStatus.values) {
          final pill = find.byWidgetPredicate(
            (w) => w is ProStatusPill && w.status == st,
          );
          final text = t.widget<Text>(
            find.descendant(of: pill, matching: find.text(st.name)),
          );
          final bg =
              (t
                          .widget<Container>(
                            find
                                .descendant(
                                  of: pill,
                                  matching: find.byType(Container),
                                )
                                .first,
                          )
                          .decoration!
                      as BoxDecoration)
                  .color!;
          final r = contrast(text.style!.color!, bg);
          expect(r, greaterThanOrEqualTo(4.5), reason: '${st.name}: $r');
        }
      });
    }

    testWidgets('availability card white text on the gradient', (t) async {
      await _pump(t, shell(tripApi()));
      final card = find.byKey(const Key('availability-card'));
      final deco =
          t
                  .widget<Container>(
                    find
                        .descendant(of: card, matching: find.byType(Container))
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      final colors = (deco.gradient! as LinearGradient).colors;
      final sub = t.widget<Text>(
        find.descendant(
          of: card,
          matching: find.text('You will receive new assignments'),
        ),
      );
      for (final c in colors) {
        expect(contrast(Colors.white, c), greaterThanOrEqualTo(4.5));
        expect(contrast(sub.style!.color!, c), greaterThanOrEqualTo(4.5));
      }
    });
  });

  group('semantics', () {
    testWidgets('dashboard: headings, switch label, bottom nav', (t) async {
      final h = t.ensureSemantics();
      await _pump(t, shell(tripApi()));
      expect(
        t.getSemantics(find.text('My jobs today')),
        isA<SemanticsNode>().having((n) => n.label, 'label', 'My jobs today').having((n) => n.flagsCollection.isHeader, 'header', isTrue),
      );
      final sw = t.getSemantics(find.byKey(const Key('availability-switch')));
      expect(sw.label, 'Available for new jobs');
      expect(sw.flagsCollection.isToggled, isNot(Tristate.none));
      for (final (key, label, selected) in [
        ('tab-home', 'Home', true),
        ('tab-orders', 'Orders', false),
        ('tab-schedule', 'Schedule', false),
        ('tab-profile', 'Profile', false),
      ]) {
        final n = t.getSemantics(find.byKey(Key(key)));
        expect(n.label, label);
        expect(n.flagsCollection.isButton, isTrue);
        expect(n.flagsCollection.isSelected, selected
            ? Tristate.isTrue
            : Tristate.isFalse);
      }
      h.dispose();
    });

    testWidgets('pushed screens: title is a heading, back is labelled', (
      t,
    ) async {
      final h = t.ensureSemantics();
      await _pump(t, const Scaffold());
      unawaited(
        Navigator.of(t.element(find.byType(Scaffold))).push(
          MaterialPageRoute<void>(builder: (_) => SupportScreen(api: tripApi())),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.getSemantics(find.text('My requests').first),
        isA<SemanticsNode>().having((n) => n.label, 'label', 'My requests').having((n) => n.flagsCollection.isHeader, 'header', isTrue),
      );
      // The AppBar back arrow is a labelled button (Material tooltip).
      final back = t.getSemantics(find.byType(BackButton));
      expect(back.flagsCollection.isButton, isTrue);
      expect(back.label, isNotEmpty);
      h.dispose();
    });

    testWidgets('job details: heading, progress steps, one node per pill', (
      t,
    ) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        JobScreen(
          job: ui.job(
            JobStatus.enRoute,
            id: 'x',
            slot: DateTime(2026, 12, 14, 14),
            title: 'Fix tap',
            orderNumber: 'Z-1',
            customerName: 'Aynur',
          ),
          api: tripApi(),
        ),
      );
      expect(
        t.getSemantics(find.text('Order details')),
        isA<SemanticsNode>().having((n) => n.label, 'label', 'Order details').having((n) => n.flagsCollection.isHeader, 'header', isTrue),
      );
      final cur = t.getSemantics(find.byKey(const Key('job-step-enRoute')));
      expect(cur.label, 'On the way');
      expect(cur.flagsCollection.isSelected, Tristate.isTrue);
      final other = t.getSemantics(find.byKey(const Key('job-step-arrived')));
      expect(other.flagsCollection.isSelected, Tristate.isFalse);
      // The status pill is a single labelled node: the inner icon and text
      // must not be announced a second time.
      for (final p in find.byType(ProStatusPill).evaluate()) {
        final n = t.getSemantics(find.byWidget(p.widget));
        expect(n.label, isNotEmpty);
        expect(n.childrenCount, 0);
      }
      h.dispose();
    });
  });
}
