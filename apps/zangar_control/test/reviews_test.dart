import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/ui/reviews_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakeReviews implements ReviewsApi {
  var items = <ControlReview>[];
  Object? listError;
  final listCalls = <bool?>[];
  final publishCalls = <String>[];

  @override
  Future<List<ControlReview>> list({bool? published}) async {
    listCalls.add(published);
    if (listError != null) throw listError!;
    return [for (final r in items) if (published == null || r.published == published) r];
  }

  final detailCalls = <String>[];

  @override
  Future<ControlReviewDetail> review(String id) async {
    detailCalls.add(id);
    final r = items.firstWhere((e) => e.id == id);
    return ControlReviewDetail(
      review: r,
      orderStatus: 'completed',
      slot: DateTime(2026, 12, 12, 10),
      street: 'Абая 10',
      apartment: '25',
    );
  }

  @override
  Future<void> setPublished(String reviewId, bool published) async {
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
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: ReviewsScreen(api: api)),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('moderation queue: publish from pending, unpublish from published', (t) async {
    final api = FakeReviews()
      ..items = [_review('r1', published: false), _review('r2', published: true)];
    await _pump(t, api);
    expect(api.listCalls, [null]);
    expect(find.byKey(const Key('review-r1')), findsOneWidget);
    expect(find.byKey(const Key('review-r2')), findsOneWidget);
    expect(find.text('Качественно и быстро'), findsNWidgets(2));

    await t.tap(find.byKey(const Key('reviews-filter-pending')));
    await t.pumpAndSettle();
    expect(api.listCalls, [null, false]);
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
    expect(find.text('Детали отзыва'), findsOneWidget);
    expect(find.textContaining('Абая 10'), findsWidgets);
    expect(find.textContaining('Z-100501'), findsWidgets);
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
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ReviewsScreen(api: api)),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
