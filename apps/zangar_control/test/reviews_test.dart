import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/ui/reviews_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakeReviews implements ReviewsApi {
  var items = <ControlReview>[];
  Object? listError;
  Object? detailError;
  final listCalls = <bool?>[];
  final partnerCalls = <String?>[];
  final publishCalls = <String>[];

  @override
  Future<ReviewSummary> summary() async => (
    total: items.length,
    average: items.isEmpty ? null : items.fold<int>(0, (a, b) => a + b.rating) / items.length,
    positive: items.where((e) => e.rating >= 4).length,
    neutral: items.where((e) => e.rating == 3).length,
    negative: items.where((e) => e.rating <= 2).length,
  );

  @override
  Future<List<ControlReview>> list({
    bool? published,
    ReviewState? state,
    String q = '',
    int? rating,
    DateTime? from,
    DateTime? to,
    String? offerId,
    String? specialistId,
    String? partnerId,
    int limit = 200,
    int offset = 0,
  }) async {
    listCalls.add(published);
    partnerCalls.add(partnerId);
    if (listError != null) throw listError!;
    return items
        .where(
          (r) =>
              (published == null || r.published == published) &&
              (rating == null || r.rating == rating) &&
              (r.comment ?? '').contains(q),
        )
        .skip(offset)
        .take(limit)
        .toList();
  }

  @override
  Future<String> photoViewUrl(String reviewId, String photoId) => throw StateError('No test storage');

  final detailCalls = <String>[];

  @override
  Future<ControlReviewDetail> review(String id) async {
    detailCalls.add(id);
    if (detailError != null) throw detailError!;
    final r = items.firstWhere((e) => e.id == id);
    return ControlReviewDetail(
      review: r,
      history: [(published: r.published, at: DateTime(2026, 12, 14, 10))],
      orderStatus: 'completed',
      slot: DateTime(2026, 12, 12, 10),
      street: 'Абая 10',
      apartment: '25',
    );
  }

  @override
  Future<void> setPublished(String reviewId, bool published, {String? reason}) async {
    publishCalls.add('$reviewId:$published');
    items = [for (final r in items) r.id == reviewId ? r.copyWith(published: published) : r];
  }
}

ControlReview _review(String id, {required bool published}) => ControlReview(
  id: id,
  bookingId: 'b-$id',
  orderNumber: 'Z-100501',
  serviceTitle: 'Установка кондиционера',
  partnerName: 'Мастер ТОО',
  rating: 5,
  comment: 'Качественно и быстро',
  punctual: true,
  quality: false,
  tidy: true,
  published: published,
  createdAt: '2026-12-14T10:00:00Z',
);

Future<void> _pump(WidgetTester t, FakeReviews api) async {
  // 800 logical: the card list. The phone queue is covered by phone_queue_test.dart.
  t.view.physicalSize = const Size(1600, 3200);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ReviewsScreen(api: api)),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('server paging, rating and submitted search reset the queue', (t) async {
    final api = FakeReviews()..items = [for (var i = 0; i < 11; i++) _review('r$i', published: false)];
    await _pump(t, api);
    await t.tap(find.byKey(const Key('rv-next')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-r10')), findsOneWidget);
    await t.tap(find.byKey(const Key('rv-prev')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-r0')), findsOneWidget);
    await t.tap(find.byKey(const Key('rv-rating')));
    await t.pumpAndSettle();
    await t.tap(find.text('2 ★'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('rv-rating')));
    await t.pumpAndSettle();
    await t.tap(find.text('5 ★'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-r0')), findsOneWidget);
    await t.enterText(find.byKey(const Key('rv-search')), 'нет совпадений');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
  });

  testWidgets('moderation queue: publish from pending, unpublish from published', (t) async {
    final api = FakeReviews()..items = [_review('r1', published: false), _review('r2', published: true)];
    await _pump(t, api);
    // The queue opens on what waits for a decision.
    expect(api.listCalls, everyElement(false));
    expect(find.byKey(const Key('review-r1')), findsOneWidget);
    expect(find.byKey(const Key('review-r2')), findsNothing);

    await t.tap(find.byKey(const Key('review-publish-r1')));
    await t.pumpAndSettle();
    expect(api.publishCalls, ['r1:true']);
    // Reloaded under the pending filter: the just-published review leaves the queue.
    expect(find.byKey(const Key('review-r1')), findsNothing);
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('reviews-filter-published')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reviews-filter-published')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-unpublish-r1')), findsOneWidget);
    await t.tap(find.byKey(const Key('review-unpublish-r1')));
    await t.pumpAndSettle();
    expect(api.publishCalls, ['r1:true', 'r1:false']);
  });

  testWidgets('card tap opens the review detail with order context', (t) async {
    final api = FakeReviews()..items = [_review('r1', published: false)];
    await _pump(t, api);
    await t.tap(find.byKey(const Key('review-r1')));
    await t.pumpAndSettle();
    expect(api.detailCalls, ['r1']);
    expect(find.text('Детали отзыва Z-100501'), findsOneWidget);
    expect(find.textContaining('Абая 10'), findsWidgets);
    expect(find.textContaining('Z-100501'), findsWidgets);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('История модерации'), findsOneWidget);
    final toggle = find.byKey(const Key('rv-toggle'));
    await t.ensureVisible(toggle);
    await t.pumpAndSettle();
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(api.publishCalls, ['r1:true']);
    // The published review leaves the queue of waiting ones.
    expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
  });

  testWidgets('wide queue: the chip carries the count and clearing it shows every review', (t) async {
    final api = FakeReviews()..items = [_review('r1', published: false), _review('r2', published: true)];
    await _pump(t, api);
    t.view.physicalSize = const Size(2880, 1800);
    await t.pumpAndSettle();
    expect(find.text('Не опубликованы · 1'), findsOneWidget);
    expect(find.byKey(const Key('review-r2')), findsNothing);
    await t.tap(find.byKey(const Key('reviews-filter-pending')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-r2')), findsOneWidget);
    expect(find.text('Не опубликованы'), findsOneWidget);
  });

  testWidgets('failed detail is retryable, publication stays unavailable', (t) async {
    final api = FakeReviews()
      ..items = [_review('r1', published: false)]
      ..detailError = Exception();
    await _pump(t, api);
    await t.tap(find.byKey(const Key('review-r1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rv-toggle')), findsNothing);
    api.detailError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(api.detailCalls, ['r1', 'r1']);
    expect(find.byKey(const Key('rv-toggle')), findsOneWidget);
  });

  testWidgets('forbidden list shows the access denied screen', (t) async {
    final api = FakeReviews()..listError = const ControlApiException(403, 'forbidden');
    await _pump(t, api);
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
  });

  testWidgets('fits 320 dp at 200 % text', (t) async {
    t.view.physicalSize = const Size(640, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final api = FakeReviews()..items = [_review('r1', published: false)];
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: ReviewsScreen(api: api)),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
