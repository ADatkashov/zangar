import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/specialists/specialist_requests_api.dart';
import 'package:zangar_control/ui/moderation_specialist_view.dart';
import 'package:zangar_control/ui/reviews_screen.dart';
import 'package:zangar_control/shell/disputes_support_section.dart';
import 'package:zangar_control/ui/moderation_screen.dart';
import 'package:zangar_control/applications/applications_api.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart';

import 'reviews_test.dart' show FakeReviews;
import 'ops_screens_test.dart' show FakeCases;
import 'support_orders_actions_test.dart' show FakeSla, SlaSupport;
import 'ui_test.dart' show FakeApi;
import 'support/admin_fakes.dart' show setView;
import 'wiring_screens_test.dart' show FakeInsights, FakeRequests;
import 'package:zangar_control/reviews/reviews_api.dart' show ControlReview;

/// The phone composition of the decision queues (Figma 127:252000, 127:252123): what moved into the sheet stays
/// reachable.
Future<void> _pump(WidgetTester t, Widget child, {Size size = const Size(390, 844), String locale = 'ru'}) async {
  await setView(t, size, locale: locale);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: ControlBackends(reviewInsights: FakeInsights(), child: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)).last);
  await t.pumpAndSettle();
}

class _Requests extends FakeRequests {
  final asked = <RequestStatus?>[];

  @override
  Future<ConnectionRequestPage> requests({RequestStatus? status, String query = '', int limit = 20, int offset = 0}) {
    asked.add(status);
    return super.requests(status: status, query: query, limit: limit, offset: offset);
  }
}

ApplicationsApi _applications() => ApplicationsApi(
  baseUrl: 'http://x',
  send: (request) async => http.Response('[{"id":"a1","status":"SUBMITTED","company":{"officialName":"A","legalForm":"LLP"}}]', 200),
);

ControlReview _review(String id, bool published) => ControlReview(
  id: id,
  bookingId: 'b$id',
  orderNumber: 'Z-1',
  serviceTitle: 'Установка',
  partnerName: 'Мастер',
  rating: 1,
  comment: 'Долго',
  punctual: true,
  quality: true,
  tidy: true,
  published: published,
  createdAt: '2026-12-14T10:00:00Z',
);

void main() {
  testWidgets('specialist requests wait as new and in review; all and single statuses stay reachable', (t) async {
    final api = _Requests();
    await _pump(t, Scaffold(body: SpecialistModerationView(api: api, tabs: const [])));
    expect(api.asked, containsAll([RequestStatus.newRequest, RequestStatus.inReview]));
    expect(find.text('Ждут решения · 6'), findsOneWidget);
    api.asked.clear();
    await _tap(t, 'spq-all');
    expect(api.asked, [null]);
    await _tap(t, 'queue-more');
    expect(find.byKey(const Key('spq-search')), findsOneWidget);
    await t.tap(find.byKey(const Key('spq-status')));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Одобрен').last);
    await t.pumpAndSettle();
    expect(api.asked.last, RequestStatus.approved);
    expect(t.takeException(), isNull);
  });

  testWidgets('reviews: the queue first, then published and complaints; no sheet behind the chips', (t) async {
    final api = FakeReviews()..items = [_review('r1', false), _review('r2', true)];
    await _pump(t, ReviewsScreen(api: api));
    expect(find.text('Не опубликованы · 1'), findsOneWidget);
    expect(find.text('Оценка 1 из 5'), findsOneWidget);
    expect(find.byKey(const Key('review-r2')), findsNothing);
    expect(find.byKey(const Key('queue-more')), findsNothing);
    await _tap(t, 'reviews-filter-published');
    expect(find.byKey(const Key('review-r2')), findsOneWidget);
    await _tap(t, 'reviews-complaints');
    expect(find.byKey(const Key('rc-body')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('one review: facts, the open complaint of the company and the decision (Figma 127:252166)', (t) async {
    final api = FakeReviews()..items = [_review('rv1', false)];
    await _pump(t, ReviewsScreen(api: api));
    await _tap(t, 'review-rv1');
    expect(find.text('Отзыв №Z-1'), findsOneWidget);
    expect(find.text('1 из 5'), findsOneWidget);
    expect(find.text('«Долго»'), findsOneWidget);
    expect(find.text('Жалоба компании'), findsOneWidget);
    expect(find.text('Оскорбления'), findsOneWidget);
    expect(find.byKey(const Key('rc-decide-c1')), findsOneWidget);
    expect(find.text('Опубликовать'), findsOneWidget);
    expect(find.text('Скрыть'), findsNothing);
    await _tap(t, 'shell-back');
    expect(find.byKey(const Key('review-rv1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('360 dp, double text, kk: chips, rows and sheets do not overflow', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final reviews = FakeReviews()..items = [_review('r1', false)];
    final screens = <Widget>[
      DisputesSupportSection(
        disputes: FakeApi([]),
        support: SlaSupport(FakeSla()),
        segment: 0,
        onSegment: (_) {},
        onGoHome: () {},
        onGoSettings: () {},
        cases: FakeCases(),
      ),
      DisputesSupportSection(
        disputes: FakeApi([]),
        support: SlaSupport(FakeSla()),
        segment: 1,
        onSegment: (_) {},
        onGoHome: () {},
        onGoSettings: () {},
      ),
      Scaffold(body: SpecialistModerationView(api: FakeRequests(), tabs: const [])),
      ModerationScreen(applications: _applications()),
      ReviewsScreen(api: reviews),
    ];
    for (final screen in screens) {
      await _pump(t, KeyedSubtree(key: UniqueKey(), child: screen), size: const Size(360, 780), locale: 'kk');
      expect(t.takeException(), isNull, reason: '$screen');
      // The company and review queues draw their chips only.
      if (screen is ModerationScreen || screen is ReviewsScreen) {
        expect(find.byKey(const Key('queue-more')), findsNothing);
        continue;
      }
      await _tap(t, 'queue-more');
      expect(find.byKey(const Key('queue-sheet')), findsOneWidget);
      expect(t.takeException(), isNull, reason: '$screen sheet');
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
    }
  });
}
