import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/profile_company_screen.dart';
import 'package:zangar_pro/shell/profile_green_scaffold.dart';
import 'package:zangar_pro/shell/profile_header.dart';
import 'package:zangar_pro/shell/profile_help_screen.dart';
import 'package:zangar_pro/shell/profile_my_data_screen.dart';
import 'package:zangar_pro/shell/profile_sheets.dart';
import 'package:zangar_pro/ui/availability_screen.dart';
import 'package:zangar_pro/ui/job_photo_row.dart';
import 'package:zangar_pro/ui/photo_grid.dart';
import 'package:zangar_pro/ui/pro_brand.dart';
import 'package:zangar_pro/ui/report_photos.dart';
import 'package:zangar_pro/ui/review_details_screen.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/state_illustrations.dart';
import 'package:zangar_pro/ui/strings.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/pro_status_pill.dart';
import 'package:zangar_pro/ui/support_screen.dart';

import 'support/capture_fixtures.dart';
import 'support/contrast.dart';
import 'support/fake_jobs.dart' as ui show job;

/// Accessibility checks of the Pro app (findings: design/verification/pro/ACCESSIBILITY.md).
/// Contrast uses the real zangar_design / Pro theme colours; semantics use ensureSemantics.
/// Labels in the order a screen reader visits them.
List<String> _spoken(WidgetTester t) => [
  for (final n in t.semantics.simulatedAccessibilityTraversal())
    if (n.label.isNotEmpty) n.label,
];

/// Each entry is found after the previous one in the traversal.
void _expectOrder(List<String> spoken, List<String> parts) {
  var from = 0;
  for (final p in parts) {
    final i = spoken.indexWhere((l) => l.contains(p), from);
    expect(i, greaterThanOrEqualTo(0), reason: '"$p" after #$from in $spoken');
    from = i;
  }
}

Matcher _heading(String label) => isA<SemanticsNode>()
    .having((n) => n.label, 'label', label)
    .having((n) => n.flagsCollection.isHeader, 'header', isTrue);

final _review = ProReview(
  id: 'r1',
  bookingId: 'a',
  orderNumber: 'Z-10458',
  serviceTitle: 'Tap repair',
  rating: 4,
  comment: 'Neat work',
  punctual: true,
  tidy: false,
  published: true,
  createdAt: DateTime(2026, 12, 10, 16, 45),
);

const _photos = [
  JobPhoto(id: 'p1', kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1),
  JobPhoto(id: 'p2', kind: PhotoKind.after, status: PhotoStatus.uploaded, sizeBytes: 1),
  JobPhoto(id: 'p3', kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1),
];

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

  group('contrast of text over gradients and photos', () {
    const band = [Color(0xFF059669), Color(0xFF047857), Color(0xFF065F46)];

    test('profile band: large bold title and name pass 3:1', () {
      for (final c in band) {
        expect(contrast(Colors.white, c), greaterThanOrEqualTo(3));
      }
    });

    // Recorded in ACCESSIBILITY.md: fixing these changes the reference colours.
    test('profile band: small text findings at the lightest stop', () {
      final top = band.first;
      for (final alpha in [0.85, 0.9]) {
        final fg = Color.alphaBlend(Colors.white.withValues(alpha: alpha), top);
        expect(contrast(fg, top), lessThan(4.5), reason: 'resolved? update doc');
      }
      expect(
        contrast(Colors.white, const Color(0xFF34D399)),
        lessThan(3),
        reason: 'resolved? update doc',
      );
    });

    test('photo count badge passes on the worst-case white photo', () {
      final badge = Color.alphaBlend(Colors.black54, Colors.white);
      expect(contrast(Colors.white, badge), greaterThanOrEqualTo(4.5));
    });
  });

  group('photos, stars, illustrations', () {
    Future<String> url(Object _) async => 'https://storage.test/x';

    testWidgets('grid tiles are numbered within their kind', (t) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        Scaffold(body: PhotoGrid(photos: _photos, viewUrl: url, onOpen: (_) {})),
      );
      for (final (id, label) in [
        ('p1', 'Before: photo 1'),
        ('p2', 'After: photo 1'),
        ('p3', 'Before: photo 2'),
      ]) {
        final n = t.getSemantics(find.byKey(Key('photo-$id')));
        expect(n.label, label);
        expect(n.flagsCollection.isButton, isTrue);
      }
      h.dispose();
    });

    testWidgets('job row and report thumbnails are labelled', (t) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        Scaffold(
          body: Column(
            children: [
              JobPhotoRow(
                photos: _photos,
                kind: PhotoKind.before,
                onOpen: (_) {},
                thumbnail: url,
              ),
              Builder(
                builder: (c) => Row(
                  children: [
                    reportPhotoGroup(c, Strings.of(c), 'After', 1, url('p2')),
                    reportPhotoGroup(c, Strings.of(c), 'Before', 0, Future.value()),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      _expectOrder(_spoken(t), [
        '2 photos',
        'Before: photo 1',
        'Before: photo 2',
        'After: photo 1',
      ]);
      // The group without a photo gets no invented label.
      expect(
        _spoken(t).where((l) => l.startsWith('Before: photo')),
        hasLength(2),
      );
      h.dispose();
    });

    testWidgets('reviews: one rating value, order, filters', (t) async {
      final h = t.ensureSemantics();
      final api = tripApi()
        ..meData = const ProMe(
          name: 'Master',
          partnerName: 'Company',
          available: true,
          ratingAvg: 4,
          publishedReviews: 1,
          totalReviews: 1,
          completedJobs: 3,
        )
        ..reviewsData.add(_review);
      await _pump(t, ReviewsScreen(api: api));
      final card = t.getSemantics(find.byKey(const Key('review-r1'))).label;
      expect('Rating 4 out of 5'.allMatches(card), hasLength(1));
      expect(card, isNot(contains('4.0')));
      _expectOrder(card.split('\n'), [
        'Rating 4 out of 5',
        'Neat work',
        'Tap repair',
        'Z-10458',
      ]);
      _expectOrder(_spoken(t), [
        'Customer reviews',
        'Rating 4,0 out of 5',
        'Rating 5 out of 5, reviews: 0',
        'Neat work',
      ]);
      h.dispose();
    });

    testWidgets('review details: order, one rating, criteria yes/no', (
      t,
    ) async {
      final h = t.ensureSemantics();
      await _pump(t, ReviewDetailsScreen(review: _review, onOpenJob: (_) {}));
      _expectOrder(_spoken(t), [
        'Z-10458',
        'Rating 4 out of 5',
        'Neat work',
        'Punctuality: yes',
        ': no',
      ]);
      expect(_spoken(t).join(), isNot(contains('4.0')));
      h.dispose();
    });

    testWidgets('brand mark is labelled, state art is silent', (t) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        const Scaffold(
          body: Column(children: [ProBrandMark(), ProReviewsStateIllustration()]),
        ),
      );
      expect(_spoken(t), ['ZANGAR']);
      h.dispose();
    });
  });

  group('reading order', () {
    testWidgets('schedule: day, week and month views', (t) async {
      final h = t.ensureSemantics();
      final api = tripApi()
        ..scheduleData.add(
          const ProScheduleDay(weekday: 1, start: '09:00', end: '18:00'),
        );
      await _pump(t, Scaffold(body: ScheduleScreen(api: api)));
      expect(
        t.getSemantics(find.text('Day schedule')),
        _heading('Day schedule'),
      );
      _expectOrder(_spoken(t), ['Day schedule', 'Day', 'Week', 'Month', 'Today']);
      expect(find.byTooltip('Previous day'), findsOneWidget);
      expect(find.byTooltip('Next day'), findsOneWidget);
      // Time first, then the card of that job.
      _expectOrder(_spoken(t), ['08:00', 'Z-10432', '10:00', 'Z-10453']);

      await t.tap(find.byKey(const Key('schedule-mode-week')));
      await t.pumpAndSettle();
      expect(find.byTooltip('Previous week'), findsOneWidget);
      expect(find.byTooltip('Next week'), findsOneWidget);
      final now = DateTime.now();
      final chip = t.getSemantics(
        find.byKey(Key('schedule-day-${now.day}-${now.month}')),
      );
      expect(chip.label, contains('${now.day} '));
      expect(chip.label, endsWith('4 jobs'));
      expect(chip.label, isNot(contains('\n')));
      expect(chip.flagsCollection.isSelected, Tristate.isTrue);
      expect(chip.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      await t.tap(find.byKey(const Key('schedule-mode-month')));
      await t.pumpAndSettle();
      expect(find.byTooltip('Previous month'), findsOneWidget);
      final cell = t.getSemantics(
        find.byKey(Key('schedule-month-day-${now.day}-${now.month}')),
      );
      expect(cell.label, endsWith('4 jobs'));
      expect(cell.flagsCollection.isButton, isTrue);
      expect(cell.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      h.dispose();
    });

    testWidgets('profile header band', (t) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        Scaffold(
          body: ProfileHeaderBand(
            me: const ProMe(
              name: 'Master',
              partnerName: 'Company',
              available: true,
              ratingAvg: 4.8,
              publishedReviews: 2,
              totalReviews: 2,
              completedJobs: 3,
            ),
            onOpenData: () {},
          ),
        ),
      );
      _expectOrder(_spoken(t), [
        'Profile',
        'Master',
        'Company',
        'Rating 4.8 out of 5',
        '3 ',
      ]);
      h.dispose();
    });

    testWidgets('profile sub-screens: heading then content', (t) async {
      final h = t.ensureSemantics();
      final api = tripApi();
      for (final (screen, title, parts) in [
        (ProfileHelpScreen(api: api) as Widget, 'Help', <String>[]),
        (ProfileCompanyScreen(api: api), 'Company', [api.meData.partnerName]),
        (ProfileMyDataScreen(api: api), 'My data', <String>[]),
      ]) {
        await _pump(t, KeyedSubtree(key: ValueKey(title), child: screen));
        final bar = find.descendant(
          of: find.byType(ProfileGreenScaffold),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.header == true,
          ),
        );
        final heading = t.getSemantics(bar.first);
        expect(heading.flagsCollection.isHeader, isTrue);
        _expectOrder(_spoken(t), [heading.label, ...parts]);
      }
      // Initials of the avatar are not read out.
      expect(_spoken(t), isNot(contains('ТМ')));
      h.dispose();
    });

    testWidgets('choice screen announces the selected option', (t) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        ProfileChoiceScreen<String>(
          title: 'Language',
          hint: 'Pick one',
          current: 'en',
          confirmKey: const Key('ok'),
          onConfirm: (_) {},
          options: const [
            ('en', 'English', Key('en')),
            ('ru', 'Русский', Key('ru')),
          ],
        ),
      );
      _expectOrder(_spoken(t), ['Language', 'Pick one', 'English', 'Русский']);
      for (final (key, checked) in [
        ('en', CheckedState.isTrue),
        ('ru', CheckedState.isFalse),
      ]) {
        final n = t.getSemantics(find.byKey(Key(key)));
        expect(n.flagsCollection.isChecked, checked);
      }
      h.dispose();
    });

    testWidgets('availability screen: headings, back and switch named', (
      t,
    ) async {
      final h = t.ensureSemantics();
      await _pump(
        t,
        AvailabilityScreen(api: tripApi(), initialAvailable: true),
      );
      expect(
        t.getSemantics(find.text('Availability')),
        _heading('Availability'),
      );
      expect(
        t.getSemantics(find.byKey(const Key('availability-back'))).label,
        'Back',
      );
      expect(
        t.getSemantics(find.byKey(const Key('availability-screen-switch'))).label,
        'Available for new jobs',
      );
      h.dispose();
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
