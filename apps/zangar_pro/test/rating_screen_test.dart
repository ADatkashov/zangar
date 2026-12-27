import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';

import 'support/fake_jobs.dart';

ProReview _review(String id, int rating) => ProReview(
  id: id,
  bookingId: 'b$id',
  serviceTitle: 'Ремонт смесителя',
  rating: rating,
  published: true,
  createdAt: DateTime(2026, 12, 10),
);

ProMe _me(int published) => ProMe(
  name: 'Мастер',
  partnerName: 'Компания',
  available: true,
  ratingAvg: 4.7,
  publishedReviews: published,
  totalReviews: published,
  completedJobs: 3,
);

Future<void> _openRating(WidgetTester t, {required int published}) async {
  final api = FakeApi([])
    ..meData = _me(published)
    ..reviewsData.addAll([_review('a', 5), _review('b', 5), _review('c', 4)]);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ReviewsScreen(api: api),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('my-rating')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('rating shows server average and the real distribution', (
    t,
  ) async {
    await _openRating(t, published: 3);
    expect(find.text('4,7'), findsOneWidget);
    expect(find.text('2 (67%)'), findsOneWidget);
    expect(find.text('1 (33%)'), findsOneWidget);
    expect(find.text('0 (0%)'), findsNWidgets(3));
    await t.tap(find.byKey(const Key('rating-all-reviews')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rating')), findsNothing);
    expect(find.byKey(const Key('rating-summary')), findsOneWidget);
  });

  testWidgets('rating hides the distribution when reviews are truncated', (
    t,
  ) async {
    await _openRating(t, published: 250);
    expect(find.byKey(const Key('rating-distribution')), findsNothing);
    expect(find.text('Все отзывы (250)'), findsOneWidget);
  });
}
