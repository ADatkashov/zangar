import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/ui/reviews_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'reviews_test.dart' show FakeReviews;

ControlReview _r(String id, int rating, {bool published = false}) =>
    ControlReview(
      id: id,
      bookingId: 'b-$id',
      orderNumber: 'Z-1$id',
      serviceTitle: 'Услуга',
      partnerName: 'Мастер ТОО',
      rating: rating,
      comment: 'Текст $id',
      punctual: true,
      quality: false,
      tidy: false,
      published: published,
      createdAt: '2026-12-14T10:00:00Z',
    );

class _SummaryFailing extends FakeReviews {
  bool fail = true;
  @override
  Future<ReviewSummary> summary() =>
      fail ? Future.error(Exception('down')) : super.summary();
}

Future<void> _pump(
  WidgetTester t,
  FakeReviews api,
  Size size, {
  ThemeMode mode = ThemeMode.light,
  String lang = 'en',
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
      home: Scaffold(body: ReviewsScreen(api: api)),
    ),
  );
  await t.pumpAndSettle();
}

/// On a phone the summary and the filters sit in the sheet behind the last chip (Figma 127:252123).
Future<void> _openSheet(WidgetTester t) async {
  await t.tap(find.byKey(const Key('queue-more')));
  await t.pumpAndSettle();
}

void main() {
  for (final (lang, mode) in [
    ('ru', ThemeMode.light),
    ('kk', ThemeMode.dark),
    ('en', ThemeMode.dark),
  ]) {
    testWidgets(
      'phone shows the rating summary with sentiment bar ($lang, $mode)',
      (t) async {
        final api = FakeReviews()
          ..items = [_r('1', 5), _r('2', 5), _r('3', 3), _r('4', 1)];
        await _pump(t, api, const Size(360, 780), mode: mode, lang: lang);
        await _openSheet(t);
        expect(find.byKey(const Key('rv-summary')), findsOneWidget);
        expect(find.byKey(const Key('rv-summary-bar')), findsOneWidget);
        expect(find.text('3.5 / 5'), findsOneWidget); // (5+5+3+1)/4
        expect(find.text('2'), findsOneWidget); // positive
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('desktop queue follows frame 127:246153: no summary numbers', (t) async {
    final api = FakeReviews()..items = [_r('1', 5)];
    await _pump(t, api, const Size(1500, 900));
    expect(find.byKey(const Key('rv-summary')), findsNothing);
    expect(find.byKey(const Key('reviews-list')), findsOneWidget);
    expect(find.byKey(const Key('review-publish-1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('desktop company filter narrows the queue on the server and clears', (t) async {
    final api = FakeReviews()..items = [_r('1', 5)];
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1500, 900);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: zangarLightTheme(),
        home: Scaffold(
          body: ReviewsScreen(
            api: api,
            partners: FakePartners()..partnerItems = const [Partner(id: 'p1', name: 'Чисто Дом')],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rv-search')), findsNothing); // the frame draws chips only
    Future<void> choose(String label) async {
      await t.tap(find.byKey(const Key('rv-company')));
      await t.pumpAndSettle();
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    await choose('Чисто Дом');
    expect(api.partnerCalls.last, 'p1');
    await choose('Все');
    expect(api.partnerCalls.last, isNull);
  });

  testWidgets('no reviews: no sentiment bar, honest dash for the average', (
    t,
  ) async {
    await _pump(t, FakeReviews(), const Size(360, 780));
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    await _openSheet(t);
    expect(find.byKey(const Key('rv-summary-bar')), findsNothing);
    expect(find.text('—'), findsOneWidget);
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
  });

  testWidgets('failed summary is retryable on a phone', (t) async {
    final api = _SummaryFailing()..items = [_r('1', 4)];
    await _pump(t, api, const Size(360, 780));
    await _openSheet(t);
    expect(find.byKey(const Key('rv-summary-retry')), findsOneWidget);
    expect(find.byKey(const Key('rv-summary')), findsNothing);
    api.fail = false;
    await t.tap(find.byKey(const Key('rv-summary-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rv-summary')), findsOneWidget);
  });

  testWidgets(
    'rating filter shows the selected value and detail header has back + badge',
    (t) async {
      final api = FakeReviews()..items = [_r('1', 5), _r('2', 4)];
      await _pump(t, api, const Size(390, 800));
      await _openSheet(t);
      expect(
        find.descendant(
          of: find.byKey(const Key('rv-rating')),
          matching: find.text('Rating '),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('rv-rating')));
      await t.pumpAndSettle();
      await t.tap(find.text('4 ★'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('rv-rating')),
          matching: find.text('4 '),
        ),
        findsOneWidget,
      );
      // Close the sheet.
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('review-2')));
      await t.pumpAndSettle();
      expect(find.text('Review details Z-12'), findsOneWidget);
      expect(find.byKey(const Key('rv-back')), findsOneWidget);
      expect(find.text('Pending'), findsWidgets);
      await t.tap(find.byKey(const Key('rv-back')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('review-2')), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
