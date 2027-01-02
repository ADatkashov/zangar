import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/reviews/review_insights_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/specialists/specialist_profile_api.dart';
import 'package:zangar_control/specialists/specialist_requests_api.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_control/ui/reviews_screen.dart';
import 'package:zangar_control/ui/specialist_profile.dart';
import 'package:zangar_control/ui/specialist_requests_view.dart';
import 'package:zangar_control/ui/specialists_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'reviews_test.dart' show FakeReviews;
import 'support/admin_fakes.dart' show setView;

Future<void> pump(WidgetTester t, Widget child, {ControlBackends Function(Widget)? wrap, Size size = const Size(1300, 900), String locale = 'ru'}) async {
  await setView(t, size, locale: locale);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: wrap == null ? child : wrap(child)),
    ),
  );
  await t.pumpAndSettle();
}

class FakePage implements OrdersPageApi {
  final calls = <Map<String, Object?>>[];
  @override
  Future<OrderRowsPage> page({String? status, String? city, String? offerId, String? specialistId, DateTime? from, DateTime? to, bool? problem, String query = '', int page = 1, int size = 20, String? group}) async {
    calls.add({'status': status, 'problem': problem, 'q': query, 'page': page, 'size': size});
    return OrderRowsPage(
      page: page,
      size: size,
      total: 25,
      problems: 3,
      items: [
        OrderRowDto(
          id: 'o1', orderNumber: 'Z-1', status: 'accepted', serviceTitle: 'Электрик', partnerName: 'Мастер ТОО', clientSubject: 'sub-1',
          clientName: 'Айгуль К.', slot: DateTime(2026, 12, 8, 10), createdAt: DateTime(2026, 12, 7, 9), street: 'Абая 10', apartment: '25',
          priceFrom: 12000, currency: 'KZT', problem: true, problemReason: 'dispute',
        ),
        OrderRowDto(
          id: 'o2', orderNumber: 'Z-2', status: 'pending', serviceTitle: 'Сантехник', partnerName: 'Мастер ТОО', clientSubject: 'sub-2',
          slot: DateTime(2026, 12, 9, 10), createdAt: DateTime(2026, 12, 7, 9), problem: false,
        ),
      ],
    );
  }
}

class FakeRequests implements SpecialistRequestsApi {
  final decisions = <String>[];
  var status = RequestStatus.newRequest;
  @override
  Future<ConnectionRequestPage> requests({RequestStatus? status, String query = '', int limit = 20, int offset = 0}) async => (
    total: 1,
    counts: (created: 4, inReview: 2, approved: 7, rejected: 1),
    items: [
      ConnectionRequest(
        id: 'r1', specialistId: 's1', name: 'Руслан А.', partnerId: 'p1', partnerName: 'Мастер ТОО', status: this.status,
        createdAt: DateTime.utc(2026, 12, 10, 10), phone: '+7 701', specialtyRu: 'Сантехник', city: 'almaty',
      ),
    ],
  );

  @override
  Future<ConnectionRequest> decide(String id, RequestStatus decision, {String? reason}) async {
    decisions.add('$id:${decision.wire}:${reason ?? ''}');
    return ConnectionRequest(id: id, specialistId: 's1', name: 'Руслан А.', partnerId: 'p1', partnerName: 'M', status: decision, createdAt: DateTime.utc(2026, 12, 10));
  }

  @override
  Future<SpecialistServicePage> services({String query = '', String? specialistId, String? categoryId, bool? active, String sort = 'title', bool descending = false, int limit = 20, int offset = 0}) async => (
    total: 1,
    items: [
      const SpecialistService(
        offerId: 'of1', title: 'Установка розетки', specialistId: 's1', specialistName: 'Руслан А.', specialistVerified: true,
        reviews: 3, priceFrom: 5000, currency: 'KZT', durationMinutes: 60, active: true, rating: 4.5,
      ),
    ],
  );

  final links = <String>[];
  @override
  Future<void> setServiceLink(String specialistId, String offerId, {required bool active}) async => links.add('$specialistId:$offerId:$active');
}

class FakeProfile implements SpecialistProfileApi {
  Object? activeError;
  var active = true;
  SpecialistProfile get _p => SpecialistProfile(
    id: 's1', name: 'Ерлан', partnerId: 'p1', partnerName: 'Мастер', active: active, verified: true, restricted: false, available: true,
    createdAt: DateTime.utc(2026, 12, 1), orders: 10, completed: 8, cancelled: 2, successPercent: 80, rating: 4.5, reviews: 3,
    documents: const [], specialtyRu: 'Электрик',
  );
  @override
  Future<SpecialistProfile> profile(String id) async => _p;
  @override
  Future<SpecialistProfile> edit(String id, {required String name, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) async => _p;
  @override
  Future<SpecialistProfile> setActive(String id, {required bool active}) async {
    if (activeError != null) throw activeError!;
    this.active = active;
    return _p;
  }
}

class FakeInsights implements ReviewInsightsApi {
  final decisions = <String>[];
  final replied = <String>[];
  @override
  Future<ComplaintPage> complaints({String? status, String? reason, String? priority, String query = '', DateTime? from, DateTime? to, int limit = 20, int offset = 0}) async => (
    total: 1,
    counts: (created: 5, inWork: 2, resolved: 3, rejected: 1),
    items: [
      ReviewComplaint(
        id: 'c1', number: 'C-000001', reviewId: 'rv1', orderNumber: 'Z-9', rating: 1, reviewPublished: true, partnerName: 'Мастер ТОО',
        reason: 'abusive', priority: 'high', status: 'new', createdAt: DateTime.utc(2026, 12, 10, 10), reviewComment: 'Плохо',
      ),
    ],
  );
  @override
  Future<ReviewComplaint> decide(String id, String decision, {String? resolution, bool hideReview = false}) async {
    decisions.add('$id:$decision:${resolution ?? ''}:$hideReview');
    return ReviewComplaint(
      id: id, number: 'C-000001', reviewId: 'rv1', orderNumber: 'Z-9', rating: 1, reviewPublished: !hideReview, partnerName: 'M', reason: 'abusive',
      priority: 'high', status: decision, createdAt: DateTime.utc(2026, 12, 10),
    );
  }

  @override
  Future<RatingAnalytics> analytics({DateTime? from, DateTime? to, String? city, String? categoryId, int minReviews = 20, int top = 5}) async => (
    total: 10, average: 4.5, delta: 0.1, positive: 8, neutral: 1, negative: 1, withDispute: 2, bucket: 'day',
    distribution: [for (var i = 1; i <= 5; i++) (stars: i, count: i)],
    timeline: [(date: DateTime(2026, 12, 1), average: 4.5, reviews: 3), (date: DateTime(2026, 12, 2), average: null, reviews: 0)],
    topSpecialists: [(id: 's1', name: 'Ерлан', specialty: 'Электрик', average: 4.9, reviews: 25)],
    moderation: (published: 8, hidden: 1, pending: 1),
    categories: [(id: 'c1', titleRu: 'Электрика', titleKk: null, titleEn: null, average: 4.8, reviews: 5, delta: null)],
  );

  @override
  Future<List<ReviewReply>> replies(String reviewId) async => [ReviewReply(id: 'a', authorRole: 'business', body: 'Ответ бизнеса', createdAt: DateTime.utc(2026, 12, 9))];
  @override
  Future<ReviewReply> reply(String reviewId, String body) async {
    replied.add(body);
    return ReviewReply(id: 'b', authorRole: 'control', body: body, createdAt: DateTime.utc(2026, 12, 10));
  }
}

void main() {
  group('orders on the server-paged list', () {
    testWidgets('wide table shows the client, the problem marker and sends filters and pages to the server', (t) async {
      final page = FakePage();
      await pump(t, OrdersScreen(api: FakeOrders(), pageApi: page));
      expect(page.calls.single, {'status': null, 'problem': null, 'q': '', 'page': 1, 'size': 10});
      expect(find.text('Айгуль К.'), findsOneWidget);
      expect(find.text('Без имени'), findsOneWidget);
      expect(find.byKey(const Key('order-problem-o1')), findsOneWidget);
      expect(find.byKey(const Key('order-problem-o2')), findsNothing);
      expect(find.text('sub-1'), findsNothing); // the opaque subject is never shown
      expect(find.descendant(of: find.byKey(const Key('seg-problems')), matching: find.text('3')), findsOneWidget);

      await t.tap(find.byKey(const Key('seg-problems')));
      await t.pumpAndSettle();
      expect(page.calls.last['problem'], true);
      expect(page.calls.last['page'], 1);

      await t.tap(find.byKey(const Key('seg-completed')));
      await t.pumpAndSettle();
      expect(page.calls.last['status'], 'completed');
      expect(page.calls.last['problem'], isNull);

      await t.enterText(find.byKey(const Key('orders-search')), 'Z-1');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(page.calls.last['q'], 'Z-1');

      await t.tap(find.byKey(const Key('orders-next')));
      await t.pumpAndSettle();
      expect(page.calls.last['page'], 2);
      expect(t.takeException(), isNull);
    });

    testWidgets('compact cards do not overflow and the backends lookup works', (t) async {
      final page = FakePage();
      await pump(t, OrdersScreen(api: FakeOrders()), size: const Size(390, 800), wrap: (c) => ControlBackends(ordersPage: page, child: c));
      expect(page.calls, isNotEmpty);
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
      // The phone frame's row carries number, company and time only.
      expect(find.byKey(const Key('order-client-o1')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('a failed load shows retry', (t) async {
      final page = _Failing();
      await pump(t, OrdersScreen(api: FakeOrders(), pageApi: page));
      expect(find.byKey(const Key('orders-failed')), findsOneWidget);
      page.fail = false;
      await t.tap(find.descendant(of: find.byKey(const Key('orders-failed')), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
    });
  });

  group('specialists', () {
    testWidgets('requests: tabs with server counters, approve, reject needs a reason', (t) async {
      final api = FakeRequests();
      await pump(t, SpecialistRequestsView(api: api));
      expect(find.text('Новые (4)'), findsOneWidget);
      expect(find.text('На проверке (2)'), findsOneWidget);
      await t.tap(find.byKey(const Key('spq-approve-r1')));
      await t.pumpAndSettle();
      expect(api.decisions.single, 'r1:approved:');
      await t.tap(find.byKey(const Key('spq-reject-r1')));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(find.byKey(const Key('reason-confirm'))).onPressed, isNull);
      await t.enterText(find.byKey(const Key('reason-field')), 'нет документов');
      await t.pump();
      await t.tap(find.byKey(const Key('reason-confirm')));
      await t.pumpAndSettle();
      expect(api.decisions.last, 'r1:rejected:нет документов');
      expect(t.takeException(), isNull);
    });

    testWidgets('decided request offers no actions', (t) async {
      final api = FakeRequests()..status = RequestStatus.approved;
      await pump(t, SpecialistRequestsView(api: api));
      expect(find.byKey(const Key('spq-approve-r1')), findsNothing);
    });

    testWidgets('screen hub shows the three tabs and the services toggle unlinks', (t) async {
      final api = FakeRequests();
      await pump(t, SpecialistsScreen(api: FakePartners(), orders: FakeOrders()), wrap: (c) => ControlBackends(specialistRequests: api, child: c));
      await t.tap(find.text('Услуги специалистов'));
      await t.pumpAndSettle();
      expect(find.text('Установка розетки'), findsOneWidget);
      await t.tap(find.byKey(const Key('sps-toggle-of1-s1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      expect(api.links.single, 's1:of1:false');
      await t.tap(find.text('Заявки на подключение'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('spq-r1')), findsOneWidget);
    });

    testWidgets('profile: counters, honest empty documents, 409 has_open_jobs explained', (t) async {
      final api = FakeProfile()..activeError = const ControlApiException(409, 'has_open_jobs');
      await pump(t, SpecialistProfileScreen(api: FakePartners(), profileApi: api, initial: FakePartners().globalItems.first));
      expect(find.byKey(const Key('spf-documents-empty')), findsOneWidget);
      expect(find.byKey(const Key('spf-completed')), findsOneWidget);
      await t.tap(find.byKey(const Key('spf-active')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('spf-confirm')));
      await t.pumpAndSettle();
      expect(find.textContaining('незавершённые заказы'), findsOneWidget);
      expect(api.active, isTrue);
    });

    testWidgets('profile edit form validates the name and saves', (t) async {
      final api = FakeProfile();
      await pump(t, SpecialistProfileScreen(api: FakePartners(), profileApi: api, initial: FakePartners().globalItems.first));
      await t.tap(find.byKey(const Key('spf-edit')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('spf-name')), '');
      await t.tap(find.byKey(const Key('spf-save')));
      await t.pumpAndSettle();
      expect(find.text('Обязательное поле'), findsOneWidget);
      await t.enterText(find.byKey(const Key('spf-name')), 'Ерлан Т.');
      await t.tap(find.byKey(const Key('spf-save')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('spf-details')), findsOneWidget); // back on the profile
    });
  });

  testWidgets('KK compact: requests, complaints and analytics render without overflow', (t) async {
    for (final child in <Widget>[
      SpecialistRequestsView(api: FakeRequests()),
      ReviewsScreen(api: FakeReviews()),
    ]) {
      await pump(t, child, size: const Size(360, 700), locale: 'kk', wrap: (c) => ControlBackends(reviewInsights: FakeInsights(), child: c));
      expect(t.takeException(), isNull);
    }
    await pump(t, ReviewsScreen(api: FakeReviews()), size: const Size(360, 700), locale: 'kk', wrap: (c) => ControlBackends(reviewInsights: FakeInsights(), child: c));
    await t.tap(find.byKey(const Key('queue-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Рейтинг аналитикасы'));
    await t.pumpAndSettle();
    await t.tap(find.text('Рейтинг аналитикасы'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ra-average')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('reviews', () {
    testWidgets('hub: complaints tab decides with resolution and hide; analytics tab renders', (t) async {
      final insights = FakeInsights();
      await pump(t, ReviewsScreen(api: FakeReviews()), wrap: (c) => ControlBackends(reviewInsights: insights, child: c));
      await t.tap(find.text('Жалобы'));
      await t.pumpAndSettle();
      expect(find.text('Все (11)'), findsOneWidget);
      expect(find.text('C-000001'), findsOneWidget);
      await t.tap(find.byKey(const Key('rc-decide-c1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('rc-opt-resolved')));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(find.byKey(const Key('rc-confirm'))).onPressed, isNull);
      await t.enterText(find.byKey(const Key('rc-resolution')), 'Оскорбления подтверждены');
      await t.tap(find.byKey(const Key('rc-hide')));
      await t.pump();
      await t.tap(find.byKey(const Key('rc-confirm')));
      await t.pumpAndSettle();
      expect(insights.decisions.single, 'c1:resolved:Оскорбления подтверждены:true');

      await t.tap(find.text('Аналитика рейтингов'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ra-average')), findsOneWidget);
      expect(find.text('4.50'), findsOneWidget);
      expect(find.byKey(const Key('ra-chart')), findsOneWidget);
      expect(find.text('Ерлан'), findsOneWidget);
      expect(find.text('Электрика'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('without the insights client the screen is the bare moderation queue', (t) async {
      await pump(t, ReviewsScreen(api: FakeReviews()));
      expect(find.byKey(const Key('reviews-hub')), findsNothing);
      expect(find.byKey(const Key('reviews-body')), findsOneWidget);
    });

    testWidgets('publishing asks for an optional reason when insights are wired', (t) async {
      final insights = FakeInsights();
      final reviews = FakeReviews()..items = [_review('r1')];
      await pump(t, ReviewsScreen(api: reviews), size: const Size(500, 900), wrap: (c) => ControlBackends(reviewInsights: insights, child: c));
      // On a phone a row opens the review; publication is decided there.
      await t.tap(find.byKey(const Key('review-r1')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('rv-toggle')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('rv-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reason-field')), findsOneWidget);
      await t.tap(find.byKey(const Key('reason-confirm')));
      await t.pumpAndSettle();
      expect(reviews.publishCalls, isNotEmpty);
    });
  });
}

ControlReview _review(String id) => ControlReview(
  id: id, bookingId: 'b-$id', orderNumber: 'Z-1', serviceTitle: 'Установка', partnerName: 'Мастер', rating: 5, comment: 'ok',
  punctual: true, quality: true, tidy: true, published: false, createdAt: '2026-12-14T10:00:00Z',
);

class _Failing extends FakePage {
  bool fail = true;
  @override
  Future<OrderRowsPage> page({String? status, String? city, String? offerId, String? specialistId, DateTime? from, DateTime? to, bool? problem, String query = '', int page = 1, int size = 20, String? group}) {
    if (fail) throw const ControlApiException(500, 'http_500');
    return super.page(page: page, size: size);
  }
}
