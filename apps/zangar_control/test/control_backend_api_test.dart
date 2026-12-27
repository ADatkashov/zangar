import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/catalog/service_editor_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/reviews/review_insights_api.dart';
import 'package:zangar_control/specialists/specialist_requests_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  reviewInsightsTests();
  test('service editor sends the draft and parses the detail', () async {
    late http.Request seen;
    final api = HttpServiceEditorApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        seen = build() as http.Request;
        return _json({
          'id': 's1', 'partnerId': 'p1', 'partnerName': 'P', 'city': 'almaty',
          'title': 'T', 'summary': 'S', 'priceFrom': 100, 'currency': 'KZT',
          'priceType': 'fixed', 'durationMinutes': 90, 'active': true,
          'featured': false, 'onlinePayment': true, 'requiresVisit': true,
          'imageCount': 0, 'specialistCount': 1,
          'attributes': [
            {'code': 'brand', 'value': 'X', 'sortOrder': 0},
          ],
        }, 201);
      },
    );
    final d = await api.create(
      const ServiceDraft(
        partnerId: 'p1', city: 'almaty', title: 'T', summary: 'S',
        categoryId: 'c1', priceFrom: 100, durationMinutes: 90,
      ),
    );
    expect(seen.method, 'POST');
    expect(jsonDecode(seen.body)['partnerId'], 'p1');
    expect(jsonDecode(seen.body).containsKey('active'), isFalse);
    expect(d.durationMinutes, 90);
    expect(d.attributes.single.code, 'brand');
  });

  test('connection requests parse counts and decisions carry the reason', () async {
    final bodies = <String>[];
    final api = HttpSpecialistRequestsApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        final r = build() as http.Request;
        bodies.add('${r.method} ${r.url.path}?${r.url.query} ${r.body}');
        if (r.method == 'POST') {
          return _json(_row('rejected'));
        }
        return _json({
          'total': 1,
          'counts': {'created': 2, 'inReview': 1, 'approved': 5, 'rejected': 0},
          'items': [_row('new')],
        });
      },
    );
    final page = await api.requests(status: RequestStatus.newRequest, query: ' ali ');
    expect(page.total, 1);
    expect(page.counts.inReview, 1);
    expect(page.items.single.status, RequestStatus.newRequest);
    expect(bodies.first, contains('status=new'));
    expect(bodies.first, contains('q=ali'));
    final r = await api.decide('r1', RequestStatus.rejected, reason: ' bad docs ');
    expect(r.status, RequestStatus.rejected);
    expect(bodies.last, contains('"reason":"bad docs"'));
  });

  test('server problem codes surface as ControlApiException', () async {
    final api = HttpSpecialistRequestsApi(
      baseUrl: 'https://x.test',
      send: (build) async => _json({'code': 'request_decided'}, 409),
    );
    expect(
      () => api.decide('r1', RequestStatus.approved),
      throwsA(isA<ControlApiException>().having((e) => e.code, 'code', 'request_decided')),
    );
  });
}

void reviewInsightsTests() {
  test('complaints and analytics parse the server contract', () async {
    final urls = <String>[];
    final api = HttpReviewInsightsApi(
      baseUrl: 'https://x.test',
      send: (build) async {
        final r = build() as http.Request;
        urls.add('${r.method} ${r.url.path}?${r.url.query} ${r.body}');
        if (r.url.path.endsWith('analytics')) {
          return _json({
            'total': 3, 'average': 4.5, 'delta': null, 'positive': 2,
            'neutral': 1, 'negative': 0, 'withDispute': 0, 'bucket': 'day',
            'distribution': [
              {'stars': 5, 'count': 2},
            ],
            'timeline': [
              {'date': '2026-12-01', 'average': 4.5, 'reviews': 3},
            ],
            'topSpecialists': [],
            'categories': [],
            'moderation': {'published': 3, 'hidden': 1, 'pending': 2},
          });
        }
        final c = {
          'id': 'c1', 'number': 'C-000001', 'reviewId': 'r1',
          'orderNumber': 'Z-1', 'rating': 1, 'reviewPublished': true,
          'partnerName': 'P', 'reason': 'abusive', 'priority': 'high',
          'status': 'new', 'createdAt': '2026-12-10T10:00:00Z',
        };
        return _json(
          r.method == 'POST'
              ? c
              : {
                  'total': 1,
                  'counts': {'created': 1, 'inWork': 0, 'resolved': 0, 'rejected': 0},
                  'items': [c],
                },
        );
      },
    );
    final page = await api.complaints(status: 'new');
    expect(page.items.single.number, 'C-000001');
    await api.decide('c1', 'resolved', resolution: ' ok ', hideReview: true);
    expect(urls.last, contains('"hideReview":true'));
    expect(urls.last, contains('"resolution":"ok"'));
    final a = await api.analytics();
    expect(a.delta, isNull);
    expect(a.moderation.hidden, 1);
    expect(a.distribution.single.stars, 5);
  });
}

Map<String, dynamic> _row(String status) => {
  'id': 'r1', 'specialistId': 's1', 'name': 'Ali', 'partnerId': 'p1',
  'partnerName': 'P', 'status': status, 'createdAt': '2026-12-10T10:00:00Z',
};
