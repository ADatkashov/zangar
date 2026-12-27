import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_page_api.dart';
import 'package:zangar_control/reviews/review_insights_api.dart';
import 'package:zangar_control/reviews/reviews_api.dart';
import 'package:zangar_control/specialists/specialist_profile_api.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> _profile({bool active = true}) => {
  'id': 's1', 'name': 'Ерлан', 'partnerId': 'p1', 'partnerName': 'Мастер', 'active': active, 'verified': true,
  'restricted': false, 'available': true, 'createdAt': '2026-12-01T10:00:00Z', 'orders': 10, 'completed': 8,
  'cancelled': 2, 'successPercent': 80, 'reviews': 3, 'rating': 4.5, 'experienceYears': 4,
  'documents': [
    {'id': 'd1', 'kind': 'id_card', 'status': 'approved', 'createdAt': '2026-12-02T10:00:00Z'},
  ],
};

void main() {
  test('paged orders send 1-based page, filters and parse wall-clock times and problem flags', () async {
    late http.Request seen;
    final api = HttpOrdersPageApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        seen = build() as http.Request;
        return _json({
          'page': 2, 'size': 10, 'total': 11, 'problems': 1,
          'items': [
            {
              'id': 'o1', 'orderNumber': 'Z-1', 'status': 'accepted', 'serviceTitle': 'Электрик', 'partnerName': 'Мастер',
              'clientSubject': 'sub-1', 'slot': '2026-12-08T10:00:00+06:00', 'createdAt': '2026-12-07T09:00:00+06:00',
              'problem': true, 'problemReason': 'overdue',
            },
          ],
        });
      },
    );
    final page = await api.page(status: 'accepted', problem: true, query: ' Z-1 ', page: 2, size: 10, city: 'almaty');
    expect(seen.url.queryParameters, {'status': 'accepted', 'city': 'almaty', 'problem': 'true', 'q': 'Z-1', 'page': '2', 'size': '10'});
    expect(page.items.single.slot, DateTime(2026, 12, 8, 10));
    expect(page.items.single.clientName, isNull);
    expect(page.items.single.problemReason, 'overdue');
    expect(page.problems, 1);
  });

  test('specialist profile: parse, edit sends the full replacement, deactivate surfaces has_open_jobs', () async {
    final seen = <http.Request>[];
    final api = HttpSpecialistProfileApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        final r = build() as http.Request;
        seen.add(r);
        if (r.url.path.endsWith('/active')) return _json({'code': 'has_open_jobs'}, 409);
        return _json(_profile());
      },
    );
    final p = await api.profile('s1');
    expect(p.successPercent, 80);
    expect(p.documents.single.status, 'approved');
    await api.edit('s1', name: ' Ерлан ', specialtyRu: ' ', specialtyEn: 'Electrician', experienceYears: 5);
    expect(seen.last.method, 'PUT');
    expect(jsonDecode(seen.last.body), {'name': 'Ерлан', 'specialtyEn': 'Electrician', 'experienceYears': 5});
    await expectLater(
      api.setActive('s1', active: false),
      throwsA(isA<ControlApiException>().having((e) => e.code, 'code', 'has_open_jobs')),
    );
    expect(jsonDecode(seen.last.body), {'active': false});
  });

  test('review complaints and analytics carry period, city and category; replies round-trip', () async {
    final seen = <http.Request>[];
    final api = HttpReviewInsightsApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        final r = build() as http.Request;
        seen.add(r);
        if (r.url.path.endsWith('/replies')) {
          return r.method == 'POST'
              ? _json({'id': 'r2', 'authorRole': 'control', 'body': 'ok', 'createdAt': '2026-12-08T10:00:00Z'}, 201)
              : _json([
                  {'id': 'r1', 'authorRole': 'business', 'body': 'hi', 'createdAt': '2026-12-08T09:00:00Z'},
                ]);
        }
        if (r.url.path.endsWith('analytics')) {
          return _json({
            'total': 1, 'positive': 1, 'neutral': 0, 'negative': 0, 'withDispute': 0, 'bucket': 'week',
            'distribution': [], 'timeline': [], 'topSpecialists': [], 'moderation': {'published': 1, 'hidden': 0, 'pending': 0},
            'categories': [
              {'categoryId': 'c1', 'titleRu': 'Электрика', 'average': 4.8, 'reviews': 1, 'delta': 0.1},
            ],
          });
        }
        return _json({'total': 0, 'counts': {'created': 0, 'inWork': 0, 'resolved': 0, 'rejected': 0}, 'items': []});
      },
    );
    await api.complaints(from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2026, 12, 8), status: 'new');
    expect(seen.last.url.queryParameters['from'], '2026-12-01T00:00:00.000Z');
    expect(seen.last.url.queryParameters['status'], 'new');
    final a = await api.analytics(city: 'almaty', categoryId: 'c1', top: 3);
    expect(seen.last.url.queryParameters, {'city': 'almaty', 'categoryId': 'c1', 'minReviews': '20', 'top': '3'});
    expect(a.categories.single.titleRu, 'Электрика');
    final replies = await api.replies('rv1');
    expect(replies.single.authorRole, 'business');
    final sent = await api.reply('rv1', ' ok ');
    expect(jsonDecode(seen.last.body), {'body': 'ok'});
    expect(sent.authorRole, 'control');
  });

  test('review list filters and the publication reason reach the server', () async {
    final seen = <http.Request>[];
    final api = HttpReviewsApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        final r = build() as http.Request;
        seen.add(r);
        return r.method == 'PUT' ? http.Response('', 204) : _json([]);
      },
    );
    await api.list(from: DateTime.utc(2026, 12, 1), offerId: 'o1', specialistId: 's1');
    expect(seen.last.url.queryParameters['offerId'], 'o1');
    expect(seen.last.url.queryParameters['specialistId'], 's1');
    expect(seen.last.url.queryParameters['from'], '2026-12-01T00:00:00.000Z');
    await api.setPublished('r1', false, reason: ' spam ');
    expect(jsonDecode(seen.last.body), {'published': false, 'reason': 'spam'});
    await api.setPublished('r1', true);
    expect(jsonDecode(seen.last.body), {'published': true});
  });
}
