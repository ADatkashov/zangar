import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';

Map<String, dynamic> order(String status, {String? specialist}) => {
      'id': 'o1',
      'status': status,
      'serviceId': 's1',
      'serviceTitle': 'Электрик',
      'slot': '2026-12-08T10:00:00+05:00',
      'street': 'Абая 10',
      'apartment': '-',
      'note': 'Домофон',
      'createdAt': '2026-12-07T10:00:00+05:00',
      'version': 2,
      'specialistId': specialist,
      'specialistName': specialist == null ? null : 'Ерлан',
    };

HttpOrdersApi api(Future<http.Response> Function(http.Request r) handler, [List<http.Request>? log]) => HttpOrdersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final r = build() as http.Request;
        log?.add(r);
        return handler(r);
      },
    );

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('list reads the partner queue; the tenant is never sent by the client', () async {
    final log = <http.Request>[];
    final l = await api((r) async => json([order('pending'), order('assigned', specialist: 'sp1')]), log).list();
    expect(log.single.url.path, '/api/v1/partner/booking-requests');
    expect(log.single.url.query, isEmpty);
    expect(l.first.canDecide, isTrue);
    expect(l.first.address, 'Абая 10'); // "-" apartment is hidden
    expect(l.last.specialistName, 'Ерлан');
    expect(l.last.canAssign, isTrue);
    expect(l.first.slot, DateTime(2026, 12, 8, 10));
  });

  test('decline with a reason sends the taxonomy body', () async {
    final log = <http.Request>[];
    final a = api((r) async => json(order('declined')), log);
    await a.act('o1', OrderAction.decline, declineReason: 'overloaded', declineComment: 'Все заняты');
    expect(log.single.method, 'POST');
    expect(log.single.url.path, '/api/v1/partner/booking-requests/o1/decline');
    expect(jsonDecode(log.single.body), {'reason': 'overloaded', 'comment': 'Все заняты'});
    expect(log.single.headers['content-type'], contains('application/json'));
  });

  test('confirm, decline and cancel POST to the contract paths', () async {
    final log = <http.Request>[];
    final a = api((r) async => json(order('confirmed')), log);
    await a.act('o1', OrderAction.confirm);
    await a.act('o1', OrderAction.decline);
    await a.act('o1', OrderAction.cancel);
    expect(log.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/v1/partner/booking-requests/o1/confirm',
      'POST /api/v1/partner/booking-requests/o1/decline',
      'POST /api/v1/partner/booking-requests/o1/cancel',
    ]);
  });

  test('assign sends only the specialist id', () async {
    final log = <http.Request>[];
    final o = await api((r) async => json(order('assigned', specialist: 'sp1')), log).assign('o1', 'sp1');
    expect(jsonDecode(log.single.body), {'specialistId': 'sp1'});
    expect(log.single.url.path, endsWith('/o1/assign'));
    expect(o.status, OrderStatus.assigned);
  });

  test('specialists are mapped with the linked flag', () async {
    final l = await api((r) async => json([{'id': 'sp1', 'name': 'Ерлан', 'linked': true, 'active': true}, {'id': 'sp2', 'name': 'Аида', 'linked': false, 'active': true}])).specialists();
    expect(l.map((s) => s.linked), [true, false]);
  });

  test('problem codes surface; a non-JSON gateway page does not crash', () async {
    await expectLater(api((r) async => json({'code': 'not_a_partner'}, 403)).list(), throwsA(isA<OrdersApiException>().having((e) => e.notPartner, 'notPartner', true)));
    await expectLater(api((r) async => json({'code': 'invalid_state'}, 409)).act('o1', OrderAction.confirm), throwsA(isA<OrdersApiException>().having((e) => e.invalidState, 'invalidState', true)));
    await expectLater(api((r) async => json({'code': 'specialist_busy'}, 409)).assign('o1', 'x'), throwsA(isA<OrdersApiException>().having((e) => e.slotConflict, 'slotConflict', true)));
    await expectLater(api((r) async => http.Response('<html>Bad gateway</html>', 502)).list(), throwsA(isA<OrdersApiException>().having((e) => e.code, 'code', 'http_502')));
  });

  test('all server statuses are known', () async {
    for (final s in ['pending', 'confirmed', 'declined', 'cancelled', 'assigned', 'accepted', 'en_route', 'arrived', 'in_progress', 'completed']) {
      expect((await api((r) async => json([order(s)])).list()).single.status, isA<OrderStatus>());
    }
  });

  test('cancel is offered only while the server allows it', () {
    Order o(OrderStatus s) => Order(id: 'x', status: s, serviceTitle: 't', slot: DateTime(2026), street: 's', apartment: '', version: 1);
    expect(o(OrderStatus.arrived).canCancel, isFalse);
    expect(o(OrderStatus.inProgress).canCancel, isFalse);
    expect(o(OrderStatus.enRoute).canCancel, isTrue);
    expect(o(OrderStatus.completed).isOpen, isFalse);
  });

  test('feedback reads the partner review and disputes; a missing review is not an error', () async {
    final log = <http.Request>[];
    final f = await api((r) async {
      if (r.url.path.endsWith('/review')) {
        return json({'id': 'r1', 'bookingId': 'o1', 'rating': 5, 'comment': 'Отлично', 'createdAt': '2026-12-08T12:00:00+05:00'});
      }
      return json([
        {'id': 'd1', 'bookingId': 'o1', 'reason': 'no_show', 'description': 'Не приехал', 'status': 'rejected', 'resolution': 'Приехал', 'createdAt': '2026-12-08T13:00:00+05:00', 'resolvedAt': null},
      ]);
    }, log).feedback('o1');
    expect(log.map((r) => r.url.path), ['/api/v1/partner/booking-requests/o1/review', '/api/v1/partner/booking-requests/o1/disputes']);
    expect((f.review!.rating, f.review!.comment), (5, 'Отлично'));
    expect((f.disputes.single.reason, f.disputes.single.status, f.disputes.single.resolution), ('no_show', DisputeStatus.rejected, 'Приехал'));

    final none = await api((r) async => r.url.path.endsWith('/review') ? json({'code': 'review_not_found'}, 404) : json([])).feedback('o1');
    expect(none.review, isNull);
    expect(none.isEmpty, true);
  });

  test('photos lists only server-confirmed uploads; the view URL is requested per photo', () async {
    final log = <http.Request>[];
    final a = api((r) async => r.url.path.endsWith('/view')
        ? json({'url': 'https://r2.test/x?sig=1', 'expiresAt': '2026-12-07T10:05:00Z'})
        : json([
            {'id': 'p1', 'bookingId': 'o1', 'kind': 'before', 'contentType': 'image/jpeg', 'sizeBytes': 2048, 'status': 'uploaded', 'createdAt': '2026-12-07T10:00:00Z'},
            {'id': 'p2', 'bookingId': 'o1', 'kind': 'after', 'contentType': 'image/jpeg', 'sizeBytes': 10, 'status': 'requested', 'createdAt': '2026-12-07T10:00:00Z'},
          ]), log);
    final l = await a.photos('o1');
    expect(l.map((p) => p.id), ['p1']);
    expect(log.single.url.path, '/api/v1/partner/booking-requests/o1/photos');
    expect(await a.photoViewUrl('o1', 'p1'), 'https://r2.test/x?sig=1');
    expect(log.last.url.path, '/api/v1/partner/booking-requests/o1/photos/p1/view');
  });

  test('feedback surfaces other errors', () async {
    await expectLater(api((r) async => json({'code': 'forbidden'}, 403)).feedback('o1'), throwsA(isA<OrdersApiException>()));
  });
}
