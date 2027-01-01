import 'package:zangar_client/orders/work_report.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/orders/orders_models.dart';
import 'package:zangar_client/orders/problem_photos.dart';

/// Contract-level test of the orders calls: the wire format of services/home-services/api/openapi.yaml 1.23.0.
void main() {
  final seen = <http.Request>[];
  late Map<String, http.Response> answers; // "METHOD path" -> response

  HttpBackend backend() => HttpBackend(
        baseUrl: 'https://api.test',
        send: (build) async {
          final r = build() as http.Request;
          seen.add(r);
          return answers['${r.method} ${r.url.path}'] ?? http.Response(jsonEncode({'code': 'not_found'}), 404);
        },
      );

  setUp(() {
    seen.clear();
    answers = {};
  });

  http.Response ok(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, Object?> card(String id, {String status = 'pending', String tab = 'active'}) => {
        'id': id,
        'orderNumber': 'ZG-1',
        'status': status,
        'tab': tab,
        'serviceId': 's1',
        'serviceTitle': 'Электрик',
        'category': 'Электрика',
        'imageUrl': null,
        'slot': '2026-12-07T14:00:00+05:00',
        'slotEnd': '2026-12-07T15:00:00+05:00',
        'street': 'ул. Абая 1',
        'apartment': '-',
        'priceType': 'from',
        'priceFrom': 8000,
        'currency': 'KZT',
        'finalPrice': null,
        'createdAt': '2026-12-06T10:00:00+05:00',
        'stages': [
          {'code': 'accepted', 'state': 'done'},
          {'code': 'master_waiting', 'state': 'current'},
          {'code': 'work', 'state': 'upcoming'},
          {'code': 'finish', 'state': 'upcoming'},
        ],
      };

  test('the list sends tab, search, cursor and language and maps cards, counts and the cursor', () async {
    answers['GET /api/v1/me/orders'] = ok({
      'items': [card('o1')],
      'total': 1,
      'counts': {'active': 3, 'completed': 2, 'cancelled': 1},
      'nextCursor': 'abc',
    });
    final page = await backend().orders(tab: OrdersTab.active, q: ' ZG-1 ', cursor: 'prev', limit: 10, lang: 'kk');
    final q = seen.single.url.queryParameters;
    expect(q, {'tab': 'active', 'limit': '10', 'lang': 'kk', 'q': 'ZG-1', 'cursor': 'prev'});
    expect(page.counts.active, 3);
    expect(page.nextCursor, 'abc');
    final c = page.items.single;
    expect(c.slot, DateTime(2026, 12, 7, 14)); // the Almaty wall clock, whatever the zone of this machine
    expect(c.address, 'ул. Абая 1'); // "-" means no apartment
    expect(c.stages.map((s) => s.state), ['done', 'current', 'upcoming', 'upcoming']);
  });

  test('another customer\'s order is a 404 the screens can tell apart from a failure', () async {
    answers['GET /api/v1/me/orders/x'] = ok({'code': 'booking_not_found'}, 404);
    await expectLater(backend().orderDetail('x', lang: 'ru'), throwsA(isA<BookingApiException>().having((e) => e.status, 'status', 404)));
  });

  test('cancel sends the reason only when there is one; reschedule sends the offset slot', () async {
    answers['POST /api/v1/booking-requests/o1/cancel'] = ok({});
    answers['POST /api/v1/booking-requests/o1/reschedule'] = ok({});
    final b = backend();
    await b.cancelOrder('o1', reason: '  Передумал ');
    expect(jsonDecode(seen.last.body), {'reason': 'Передумал'});
    await b.cancelOrder('o1');
    expect(jsonDecode(seen.last.body), <String, Object?>{});
    await b.rescheduleOrder('o1', DateTime(2026, 12, 8, 15));
    expect(jsonDecode(seen.last.body), {'slot': '2026-12-08T15:00:00+05:00'});
  });

  test('the review carries the rating, the trimmed text, the three criteria and the photo ids', () async {
    answers['POST /api/v1/booking-requests/o1/review'] = ok({
      'id': 'r1',
      'bookingId': 'o1',
      'rating': 4,
      'comment': 'Хорошо',
      'createdAt': '2026-12-07T17:00:00+05:00',
      'criteria': {'punctual': true, 'quality': false, 'tidy': true},
      'published': false,
      'photos': [
        {'id': 'p1', 'contentType': 'image/png', 'sizeBytes': 10, 'status': 'uploaded'},
      ],
    }, 201);
    final r = await backend().submitOrderReview('o1', rating: 4, comment: ' Хорошо ', punctual: true, quality: false, tidy: true, photoIds: ['p1']);
    expect(jsonDecode(seen.single.body), {'rating': 4, 'comment': 'Хорошо', 'punctual': true, 'quality': false, 'tidy': true, 'photoIds': ['p1']});
    expect(r.published, isFalse);
    expect(r.tidy, isTrue);
    expect(r.photos.single.id, 'p1');
  });

  test('a duplicate review is a 409 already_reviewed', () async {
    answers['POST /api/v1/booking-requests/o1/review'] = ok({'code': 'already_reviewed'}, 409);
    await expectLater(
      backend().submitOrderReview('o1', rating: 5, punctual: false, quality: false, tidy: false),
      throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'already_reviewed')),
    );
  });

  test('review photos: reserve returns the upload ticket; delete accepts 204; the view URL is asked per photo', () async {
    answers['POST /api/v1/me/review-photos'] = ok({'photo': {'id': 'p9', 'status': 'requested'}, 'uploadUrl': 'https://storage.test/put', 'expiresAt': '2026-12-07T18:00:00+05:00'}, 201);
    answers['DELETE /api/v1/me/review-photos/p9'] = http.Response('', 204);
    answers['GET /api/v1/booking-requests/o1/review/photos/p9/view'] = ok({'url': 'https://storage.test/get'});
    final b = backend();
    final t = await b.reserveReviewPhoto('image/png', 100);
    expect(t.id, 'p9');
    expect(jsonDecode(seen.last.body), {'contentType': 'image/png', 'sizeBytes': 100});
    await b.deleteReviewPhoto('p9');
    expect(await b.reviewPhotoUrl('o1', 'p9'), 'https://storage.test/get');
  });

  test('the customer\'s problem photos: only uploaded ones are listed; the view URL is asked per photo', () async {
    answers['GET /api/v1/booking-requests/o1/problem-photos'] = ok([
      {'id': 'a', 'status': 'uploaded'},
      {'id': 'b', 'status': 'pending'},
    ]);
    answers['GET /api/v1/booking-requests/o1/problem-photos/a/view'] = ok({'url': 'https://storage.test/a'});
    expect(await problemPhotosApi(backend())!.problemPhotoIds('o1'), ['a']);
    expect(await problemPhotosApi(backend())!.problemPhotoUrl('o1', 'a'), 'https://storage.test/a');
  });

  test('the work report: stages in the server order and the master comment, if one was written', () async {
    answers['GET /api/v1/booking-requests/o1/work-report'] = ok({
      'stages': [
        {'id': 's1', 'position': 1, 'title': 'Diagnostics', 'status': 'done'},
        {'id': 's2', 'position': 2, 'title': 'Repair', 'status': 'in_progress'},
      ],
      'masterComment': {'comment': 'Valve replaced', 'updatedBy': 'u', 'updatedAt': '2026-12-31T10:00:00Z'},
    });
    answers['GET /api/v1/booking-requests/o2/work-report'] = ok({'stages': <Object>[], 'masterComment': null});
    final report = await workReportApi(backend())!.workReport('o1');
    expect([for (final s in report.stages) '${s.title}:${s.status}'], ['Diagnostics:done', 'Repair:in_progress']);
    expect(report.comment, 'Valve replaced');
    expect((await workReportApi(backend())!.workReport('o2')).isEmpty, isTrue);
  });

  test('the estimate document and the documents list map the server\'s states', () async {
    answers['GET /api/v1/me/orders/o1/documents'] = ok([
      {'type': 'estimate', 'state': 'available', 'updatedAt': '2026-12-07T12:00:00+05:00', 'total': 5000},
      {'type': 'completion_act', 'state': 'not_issued'},
    ]);
    answers['GET /api/v1/me/orders/o1/documents/estimate'] = ok({
      'orderId': 'o1',
      'orderNumber': 'ZG-1',
      'serviceTitle': 'Электрик',
      'masterName': 'Ерлан С.',
      'issuedAt': '2026-12-07T12:00:00+05:00',
      'lines': [
        {'id': 'l1', 'kind': 'estimate', 'title': 'Замена розетки', 'amountTenge': 5000, 'status': 'approved'},
      ],
      'approvedTotal': 5000,
      'currency': 'KZT',
    });
    final b = backend();
    final docs = await b.orderDocuments('o1');
    expect(docs.firstWhere((d) => d.type == 'estimate').available, isTrue);
    expect(docs.firstWhere((d) => d.type == 'completion_act').available, isFalse);
    final e = await b.estimateDocument('o1', lang: 'ru');
    expect(e.approvedTotal, 5000);
    expect(e.lines.single.id, 'l1');
  });
}
