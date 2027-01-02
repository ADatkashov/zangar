import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/finance/finance_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/specialists/specialist_requests_api.dart';
import 'package:zangar_control/ui/amount_format.dart';
import 'package:zangar_control/ui/finance_v31.dart';
import 'package:zangar_control/ui/moderation_specialist_filters.dart';
import 'package:zangar_control/ui/moderation_specialist_view.dart';
import 'package:zangar_control/ui/ops/manual_returns_view.dart';
import 'package:zangar_control/ui/reviews_queue_view.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'wiring_screens_test.dart' show pump;

/// Answers every request with [body] of its URL and keeps the URLs.
class _Server {
  _Server(this.body);
  final Object Function(Uri url) body;
  final asked = <Uri>[];

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final url = build().url;
    asked.add(url);
    return http.Response.bytes(utf8.encode(jsonEncode(body(url))), 200);
  }
}

Map<String, Object?> _return({bool named = true}) => {
  'id': 'r1',
  'intentId': 'p1',
  'orderId': 'o1',
  'orderNumber': 'Z-1',
  'amountTenge': 500,
  'reason': 'Не выполнено',
  'state': 'sent',
  'requestedByRole': named ? 'control' : 'business',
  'createdAt': '2026-12-29T10:00:00Z',
  if (named) ...{'partnerName': 'Чисто Дом', 'serviceTitle': 'Уборка', 'requestedByName': 'Асель О.'},
};

Map<String, Object?> _request(String partnerId, String? city) => {
  'id': 'q1',
  'specialistId': 's1',
  'name': 'Айдос',
  'partnerId': partnerId,
  'partnerName': 'СанТехПро',
  'city': city,
  'status': 'new',
  'createdAt': '2026-12-29T10:00:00Z',
};

Map<String, Object?> _review({String? state}) => {
  'id': 'v1',
  'bookingId': 'b1',
  'orderNumber': 'Z-9',
  'serviceTitle': 'Уборка',
  'partnerName': 'Чисто Дом',
  'rating': 2,
  'published': false,
  'createdAt': '2026-12-29T10:00:00Z',
  'state': ?state,
};

Object _reviews(Uri url, String? state) => url.path.endsWith('summary')
    ? {'total': 1, 'average': 2.0, 'positive': 0, 'neutral': 0, 'negative': 1}
    : [_review(state: state)];

void main() {
  group('returns', () {
    test('the period is sent and the new fields are read as optional', () async {
      var old = false;
      final server = _Server((_) => {'total': 1, if (!old) 'totalAmountTenge': 9000, 'items': [_return(named: !old)]});
      final api = HttpFinanceApi(baseUrl: 'http://x', send: server.send);

      final page = await api.paymentReturns(from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2027, 1, 1));
      expect(server.asked.single.queryParameters['from'], '2026-12-01T00:00:00.000Z');
      expect(server.asked.single.queryParameters['to'], '2027-01-01T00:00:00.000Z');
      expect(page.totalAmountTenge, 9000);
      expect((page.items.single.partnerName, page.items.single.serviceTitle, page.items.single.requestedByName), ('Чисто Дом', 'Уборка', 'Асель О.'));

      old = true;
      final before = await api.paymentReturns();
      expect(server.asked.last.queryParameters.keys, isNot(contains('from')));
      expect(before.totalAmountTenge, isNull);
      expect(before.items.single.partnerName, isNull);
    });

    testWidgets('the sum is of the whole filter; a server without the period shows no list under it', (t) async {
      var old = false;
      final server = _Server((_) => {'total': 30, if (!old) 'totalAmountTenge': 9000, 'items': [_return()]});
      await pump(t, V31Surface(child: ManualReturnsView(api: HttpFinanceApi(baseUrl: 'http://x', send: server.send))));
      expect(find.text('№Z-1 · Уборка'), findsOneWidget);
      expect(find.text('Чисто Дом'), findsOneWidget);
      expect(find.text('Асель О.'), findsOneWidget);
      expect(find.text(formatTenge(9000)), findsOneWidget);

      old = true;
      await t.tap(find.byKey(const Key('ops-period')));
      await t.pumpAndSettle();
      await t.tap(find.text('10').first);
      await t.tap(find.text('12').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Сохранить'));
      await t.pumpAndSettle();
      expect(server.asked.last.queryParameters['from'], isNotNull);
      expect(find.byKey(const Key('ret-period-ignored')), findsOneWidget);
      expect(find.byKey(const Key('return-r1')), findsNothing);
      expect(find.text('30'), findsNothing);
    });
  });

  group('specialist requests', () {
    test('company and city are sent when chosen', () async {
      final server = _Server((_) => {
        'total': 0,
        'counts': {'created': 0, 'inReview': 0, 'approved': 0, 'rejected': 0},
        'items': <Object>[],
      });
      final api = HttpSpecialistRequestsApi(baseUrl: 'http://x', send: server.send);
      await api.requests(partnerId: 'p1', city: 'almaty');
      await api.requests();
      expect(server.asked.first.queryParameters, containsPair('partnerId', 'p1'));
      expect(server.asked.first.queryParameters, containsPair('city', 'almaty'));
      expect(server.asked.last.queryParameters.keys, isNot(anyOf(contains('partnerId'), contains('city'))));
    });

    test('rows that contradict a filter show that it was ignored', () {
      ConnectionRequest row(String partner, String? city) => ConnectionRequest.fromJson(_request(partner, city).cast<String, dynamic>());
      expect(ignoredRequestFilter([row('p1', 'almaty')], company: 'p1', city: 'astana'), isFalse, reason: 'a company in two cities');
      expect(ignoredRequestFilter([row('p2', 'almaty')], company: 'p1', city: null), isTrue);
      expect(ignoredRequestFilter([row('p1', 'shymkent')], company: null, city: 'almaty'), isTrue);
      expect(ignoredRequestFilter([row('p1', null)], company: null, city: 'almaty'), isTrue);
    });

    testWidgets('the dropdowns take companies and cities from their APIs', (t) async {
      final server = _Server((_) => {
        'total': 1,
        'counts': {'created': 1, 'inReview': 0, 'approved': 0, 'rejected': 0},
        'items': [_request('p1', 'almaty')],
      });
      await pump(
        t,
        SpecialistModerationView(
          api: HttpSpecialistRequestsApi(baseUrl: 'http://x', send: server.send),
          partners: FakePartners()..partnerItems = const [Partner(id: 'p1', name: 'СанТехПро'), Partner(id: 'p2', name: 'Дом Мастер')],
          tabs: const [],
        ),
        wrap: (child) => ControlBackends(catalog: FakeCatalog(), child: child),
      );
      await t.tap(find.byKey(const Key('spq-city')));
      await t.pumpAndSettle();
      await t.tap(find.text('Астана'));
      await t.pumpAndSettle();
      expect(server.asked.last.queryParameters['city'], 'astana');

      await t.tap(find.byKey(const Key('spq-company')));
      await t.pumpAndSettle();
      await t.tap(find.text('Дом Мастер'));
      await t.pumpAndSettle();
      expect(server.asked.last.queryParameters['partnerId'], 'p2');
      // The server above ignores it: another company's row is not shown as the answer.
      expect(find.byKey(const Key('spq-filter-ignored')), findsOneWidget);
    });
  });

  group('reviews', () {
    test('state is sent and read as optional', () async {
      final server = _Server((_) => [_review(state: 'hidden'), _review()]);
      final rows = await HttpReviewsApi(baseUrl: 'http://x', send: server.send).list(published: false, state: ReviewState.hidden);
      expect(server.asked.single.queryParameters, containsPair('state', 'hidden'));
      expect(server.asked.single.queryParameters, containsPair('published', 'false'));
      expect([for (final r in rows) r.state], [ReviewState.hidden, null]);
    });

    for (final (state, unknown) in [('hidden', false), (null, true)]) {
      testWidgets('the phone chips ask by state; rows with state $state', (t) async {
        final server = _Server((url) => _reviews(url, state));
        await pump(t, ReviewsQueueView(api: HttpReviewsApi(baseUrl: 'http://x', send: server.send)), size: const Size(390, 844));
        expect(find.text('На модерации · 1'), findsOneWidget);
        expect(server.asked.where((u) => u.queryParameters['state'] == 'pending'), isNotEmpty);

        await t.tap(find.byKey(const Key('reviews-filter-hidden')));
        await t.pumpAndSettle();
        expect(server.asked.last.queryParameters['state'], 'hidden');
        // Without a state in the rows they cannot be told from pending ones, so none is listed as hidden.
        expect(find.byKey(const Key('review-v1')), unknown ? findsNothing : findsOneWidget);
        expect(find.byKey(const Key('reviews-state-unknown')), unknown ? findsOneWidget : findsNothing);
      });
    }
  });
}
