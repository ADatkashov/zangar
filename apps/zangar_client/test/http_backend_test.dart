import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

/// A fake Home Services server shaped by services/home-services/api/openapi.yaml (same status codes and problem codes).
/// It is a CONTRACT-LEVEL test double: it proves the client maps the documented wire format and never invents state.
/// The real server is exercised by `ops/dev_smoke.py` on DEV (see NEXT_TASK.md), not by this file.
class FakeHomeServices {
  final offers = [
    {
      'id': '11111111-1111-1111-1111-111111111111',
      'title': 'Уборка квартиры',
      'summary': 'Генеральная уборка',
      'priceFrom': 15000,
      'currency': 'KZT',
      'city': 'almaty',
      'master': {'name': 'Айгерим', 'photoUrl': null, 'rating': 4.8, 'reviews': 31},
      'included': ['Средства', 'Инвентарь'],
      'hours': {'start': '09:00', 'end': '18:00'},
      'slotMinutes': 60,
    },
  ];
  final bookings = <Map<String, dynamic>>[];
  final byKey = <String, Map<String, dynamic>>{};
  final requests = <http.Request>[];
  String? requiredToken;
  int unauthorizedOnce = 0;
  int? forceStatus;
  String forceBody = '';

  Future<http.Response> handle(http.Request r) async {
    requests.add(r);
    if (forceStatus != null) return http.Response(forceBody, forceStatus!);
    if (unauthorizedOnce > 0) {
      unauthorizedOnce--;
      return http.Response('', 401);
    }
    final path = r.url.path;
    if (r.method == 'GET' && path == '/api/v1/services') {
      return _ok(r.url.queryParameters['city'] == 'almaty' ? offers : []);
    }
    final slots = RegExp(r'^/api/v1/services/([^/]+)/slots$').firstMatch(path);
    if (r.method == 'GET' && slots != null) {
      final day = r.url.queryParameters['date']!;
      final busy = bookings.where((b) => ['pending', 'confirmed'].contains(b['status'])).map((b) => b['slot']).toSet();
      return _ok([
        for (var h = 9; h < 18; h++)
          {'start': '${day}T${h.toString().padLeft(2, '0')}:00:00+05:00', 'available': !busy.contains('${day}T${h.toString().padLeft(2, '0')}:00:00+05:00')},
      ]);
    }
    if (r.method == 'POST' && path == '/api/v1/booking-requests') {
      final key = r.headers['Idempotency-Key'];
      if (key == null || !RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(key)) return _problem(400, 'idempotency_key_required');
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      if (byKey.containsKey(key)) return _ok(byKey[key], 200);
      if (bookings.any((b) => b['slot'] == body['slot'] && ['pending', 'confirmed'].contains(b['status']))) return _problem(409, 'slot_taken');
      final b = {
        'id': '22222222-2222-2222-2222-22222222222${bookings.length}',
        'status': 'pending',
        'serviceId': body['serviceId'],
        'serviceTitle': offers.first['title'],
        'slot': body['slot'],
        'street': body['street'],
        'apartment': body['apartment'],
        'note': body['note'],
        'createdAt': '2026-12-06T10:00:00+05:00',
        'updatedAt': '2026-12-06T10:00:00+05:00',
      };
      bookings.add(b);
      byKey[key] = b;
      return _ok(b, 201);
    }
    final one = RegExp(r'^/api/v1/booking-requests/([^/]+)$').firstMatch(path);
    if (r.method == 'GET' && one != null) {
      final b = bookings.where((x) => x['id'] == one[1]).toList();
      return b.isEmpty ? _problem(404, 'booking_not_found') : _ok(b.first);
    }
    if (r.method == 'GET' && path == '/api/v1/booking-requests') return _ok(bookings.reversed.toList());
    final est = RegExp(r'^/api/v1/booking-requests/([^/]+)/estimates(?:/([^/]+)/(approve|reject))?$').firstMatch(path);
    if (est != null) {
      if (r.method == 'GET' && est[2] == null) return _ok([price('proposed')]);
      if (r.method == 'POST' && est[2] != null) return _ok(price(est[3] == 'approve' ? 'approved' : 'rejected'));
    }
    final rev = RegExp(r'^/api/v1/booking-requests/([^/]+)/review$').firstMatch(path);
    if (rev != null) {
      if (r.method == 'GET') return review == null ? _problem(404, 'review_not_found') : _ok(review);
      if (r.method == 'POST') {
        if (review != null) return _problem(409, 'already_reviewed');
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        return _ok(review = {'id': 'r1', 'bookingId': rev[1], 'rating': body['rating'], 'comment': body['comment'], 'createdAt': '2026-12-08T12:00:00+05:00'});
      }
    }
    final ph = RegExp(r'^/api/v1/booking-requests/([^/]+)/photos(?:/([^/]+)/view)?$').firstMatch(path);
    if (ph != null && r.method == 'GET') {
      if (ph[2] != null) return _ok({'url': 'https://r2.test/${ph[2]}?sig=1', 'expiresAt': '2026-12-08T12:05:00Z'});
      return _ok([
        {'id': 'p1', 'bookingId': ph[1], 'kind': 'before', 'contentType': 'image/jpeg', 'sizeBytes': 2048, 'status': 'uploaded', 'createdAt': '2026-12-08T12:00:00Z'},
        {'id': 'p2', 'bookingId': ph[1], 'kind': 'after', 'contentType': 'image/jpeg', 'sizeBytes': 9, 'status': 'requested', 'createdAt': '2026-12-08T12:00:00Z'},
      ]);
    }
    final cmp = RegExp(r'^/api/v1/booking-requests/([^/]+)/(completion|confirm-completion)$').firstMatch(path);
    if (cmp != null) {
      if (r.method == 'GET' && cmp[2] == 'completion') return confirmed ? _ok({'bookingId': cmp[1], 'confirmedAt': '2026-12-08T12:00:00+05:00'}) : _problem(404, 'completion_not_confirmed');
      if (r.method == 'POST' && cmp[2] == 'confirm-completion') {
        if (disputes.any((d) => d['status'] == 'open')) return _problem(409, 'dispute_open');
        confirmed = true;
        return _ok({'bookingId': cmp[1], 'confirmedAt': '2026-12-08T12:00:00+05:00'});
      }
    }
    final dsp = RegExp(r'^/api/v1/booking-requests/([^/]+)/disputes$').firstMatch(path);
    if (dsp != null) {
      if (r.method == 'GET') return _ok(disputes);
      if (r.method == 'POST') {
        if (disputes.any((d) => d['status'] == 'open')) return _problem(409, 'dispute_open');
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        final d = {'id': 'd1', 'bookingId': dsp[1], 'reason': body['reason'], 'description': body['description'], 'status': 'open', 'resolution': null, 'createdAt': '2026-12-08T12:00:00+05:00', 'resolvedAt': null};
        disputes.add(d);
        return _ok(d);
      }
    }
    return _problem(404, 'not_found');
  }

  Map<String, dynamic>? review;
  bool confirmed = false;
  final disputes = <Map<String, dynamic>>[];

  Map<String, dynamic> price(String status) => {'id': 'e1', 'bookingId': 'b', 'kind': 'extra', 'title': 'Кабель', 'amountTenge': 5000, 'note': null, 'lines': [{'id': 'pl1', 'kind': 'material', 'title': 'Провод', 'qty': 2, 'unit': 'м', 'unitPriceTenge': 2500, 'lineTotalTenge': 5000, 'position': 0}], 'status': status, 'createdAt': '2026-12-08T10:00:00+05:00'};

  /// What the partner does through the partner API: only the server changes the status.
  void partnerConfirms(String id) => bookings.firstWhere((b) => b['id'] == id)['status'] = 'confirmed';

  http.Response _ok(Object? body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});
  http.Response _problem(int status, String code) => http.Response(
      jsonEncode({'code': code, 'message': code, 'correlationId': 'c-1', 'timestamp': '2026-12-06T10:00:00Z'}), status,
      headers: {'content-type': 'application/json'});
}

void main() {
  late FakeHomeServices server;
  late Harness h;
  late HttpBackend backend;
  var keySeq = 0;

  setUp(() async {
    server = FakeHomeServices();
    h = Harness();
    // One transport for the SDK: Identity requests go to the fake IdP, API requests to the fake Home Services.
    final transport = MockClient.streaming((req, body) async {
      if (req.url.host == 'api.test') {
        final bytes = await body.toBytes();
        final r = http.Request(req.method, req.url)
          ..headers.addAll(req.headers)
          ..bodyBytes = bytes;
        final res = await server.handle(r);
        return http.StreamedResponse(Stream.value(res.bodyBytes), res.statusCode, headers: res.headers);
      }
      final bytes = await body.toBytes();
      final r = http.Request(req.method, req.url)
        ..headers.addAll(req.headers)
        ..bodyBytes = bytes;
      return h.idp.client.send(r);
    });
    h.session = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.client, issuer: issuer),
      store: h.store,
      browser: h.browser,
      httpClient: transport,
    );
    await h.session.login();
    keySeq = 0;
    backend = HttpBackend(baseUrl: 'https://api.test', send: h.session.send, newKey: () => 'key-${keySeq++}-abcdefgh');
  });

  test('Bearer token comes from the shared Identity SDK; 401 triggers exactly one refresh and a retry', () async {
    server.unauthorizedOnce = 1;
    final offers = await backend.listServices();
    expect(offers, hasLength(1));
    expect(server.requests.first.headers['Authorization'], startsWith('Bearer access-'));
    expect(server.requests.last.headers['Authorization'], startsWith('Bearer access-'));
    expect(server.requests.first.headers['Authorization'], isNot(server.requests.last.headers['Authorization']));
    expect(h.idp.refreshCount, 1);
  });

  test('catalog maps the Almaty offers from the server', () async {
    final o = (await backend.listServices()).single;
    expect(server.requests.last.url.path, '/api/v1/services'); // after the profile city lookup
    expect(server.requests.last.url.queryParameters['city'], 'almaty');
    expect((o.title, o.priceFromTenge, o.masterName, o.rating, o.reviews), ('Уборка квартиры', 15000, 'Айгерим', 4.8, 31));
    expect(o.included, ['Средства', 'Инвентарь']);
    expect(o.hours, '09:00–18:00');
  });

  test('slots keep the Almaty wall clock and mark busy ones unavailable (not hidden)', () async {
    final o = (await backend.listServices()).single;
    final day = DateTime(2026, 12, 8);
    var slots = await backend.slots(o.id, day);
    expect(slots, hasLength(9));
    expect(slots.first.start, DateTime(2026, 12, 8, 9));
    expect(slots.every((s) => s.available), isTrue);
    await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 11), street: 'Абая 1', apartment: '12'));
    slots = await backend.slots(o.id, day);
    expect(slots, hasLength(9));
    expect(slots.firstWhere((s) => s.start.hour == 11).available, isFalse);
  });

  test('submit sends the offset slot, an Idempotency-Key and "-" for an empty apartment; the status is the server\'s', () async {
    final o = (await backend.listServices()).single;
    await backend.slots(o.id, DateTime(2026, 12, 8)); // learns the offset
    final r = await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: ' Абая 1 ', comment: 'домофон 5'));
    final sent = server.requests.last;
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(sent.headers['Idempotency-Key'], 'key-0-abcdefgh');
    expect(body['slot'], '2026-12-08T10:00:00+05:00');
    expect((body['street'], body['apartment'], body['note']), ('Абая 1', '-', 'домофон 5'));
    expect(r.status, BookingStatus.pending);
    expect(r.draft.apartment, '');
    expect(r.draft.slot, DateTime(2026, 12, 8, 10));
  });

  test('every status of the server state machine (openapi 1.1.0) is understood', () async {
    final o = (await backend.listServices()).single;
    await backend.slots(o.id, DateTime(2026, 12, 8));
    final r = await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: 'Абая 1', apartment: '3'));
    const wire = {
      'pending': BookingStatus.pending, 'confirmed': BookingStatus.confirmed, 'declined': BookingStatus.declined,
      'cancelled': BookingStatus.cancelled, 'assigned': BookingStatus.assigned, 'accepted': BookingStatus.accepted,
      'en_route': BookingStatus.enRoute, 'arrived': BookingStatus.arrived, 'in_progress': BookingStatus.inProgress,
      'completed': BookingStatus.completed,
    };
    for (final e in wire.entries) {
      server.bookings.firstWhere((b) => b['id'] == r.id)['status'] = e.key;
      expect((await backend.refresh(r.id)).status, e.value, reason: e.key);
    }
  });

  test('resubmitting the same draft after a failure reuses the key: the server holds exactly one request', () async {
    final o = (await backend.listServices()).single;
    await backend.slots(o.id, DateTime(2026, 12, 8));
    final d = BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: 'Абая 1', apartment: '3');
    final first = await backend.submit(d);
    final again = await backend.submit(d);
    expect(again.id, first.id);
    expect(server.bookings, hasLength(1));
    expect(server.requests.where((r) => r.method == 'POST').map((r) => r.headers['Idempotency-Key']).toSet(), {'key-0-abcdefgh'});
    // a different draft is a different request
    await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 12), street: 'Абая 1', apartment: '3'));
    expect(server.bookings, hasLength(2));
  });

  test('a busy slot is a 409 slot_taken -> SlotTaken', () async {
    final o = (await backend.listServices()).single;
    await backend.slots(o.id, DateTime(2026, 12, 8));
    await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: 'Абая 1', apartment: '3'));
    expect(
      backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: 'Другая 2', apartment: '9')),
      throwsA(isA<SlotTaken>()),
    );
    expect(server.bookings, hasLength(1));
  });

  test('status refresh shows what the partner did through the API; the client never invents "confirmed"', () async {
    final o = (await backend.listServices()).single;
    await backend.slots(o.id, DateTime(2026, 12, 8));
    final r = await backend.submit(BookingDraft(service: o, slot: DateTime(2026, 12, 8, 10), street: 'Абая 1', apartment: '3'));
    expect((await backend.refresh(r.id)).status, BookingStatus.pending);
    server.partnerConfirms(r.id);
    final after = await backend.refresh(r.id);
    expect(after.status, BookingStatus.confirmed);
    expect((await backend.mine()).single.status, BookingStatus.confirmed);
    expect((await backend.mine()).single.draft.service.masterName, 'Айгерим'); // enriched from the catalog
  });

  test('server errors surface as BookingApiException with the problem code; a non-JSON gateway page does not crash', () async {
    server.forceStatus = 500;
    server.forceBody = '{"code":"internal_error","message":"x","correlationId":"abc"}';
    await expectLater(backend.listServices(), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'internal_error').having((e) => e.correlationId, 'cid', 'abc')));
    server.forceStatus = 502;
    server.forceBody = '<html>Bad gateway</html>';
    await expectLater(backend.listServices(), throwsA(isA<BookingApiException>().having((e) => e.status, 'status', 502).having((e) => e.code, 'code', 'http_502')));
  });

  test('the request timeout is bounded (a sleeping Render instance cannot hang the UI forever)', () async {
    final slow = HttpBackend(baseUrl: 'https://api.test', timeout: const Duration(milliseconds: 20), send: (build) => Future<http.Response>.delayed(const Duration(seconds: 1), () => http.Response('[]', 200)));
    await expectLater(slow.listServices(), throwsA(isA<Exception>()));
  });

  test('prices: list and decisions use the contract paths; the client never invents an outcome', () async {
    final p = (await backend.prices('b')).single;
    expect((p.kind, p.title, p.amountTenge, p.status), (PriceKind.extra, 'Кабель', 5000, PriceStatus.proposed));
    expect(p.items.map((i) => (i.title, i.qty, i.unit, i.totalTenge)), [('Провод', 2, 'м', 5000)]);
    expect((await backend.decidePrice('b', 'e1', approve: true)).status, PriceStatus.approved);
    expect((await backend.decidePrice('b', 'e1', approve: false)).status, PriceStatus.rejected);
    expect(server.requests.where((r) => r.url.path.contains('estimates')).map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/v1/booking-requests/b/estimates',
      'POST /api/v1/booking-requests/b/estimates/e1/approve',
      'POST /api/v1/booking-requests/b/estimates/e1/reject',
    ]);
    await backend.decidePrice('b', 'e1', approve: true, revision: 4);
    expect(server.requests.last.url.query, 'revision=4');
  });

  test('review: 404 review_not_found means "no review yet"; one review is created; a second is refused with already_reviewed', () async {
    expect(await backend.review('b'), isNull);
    final r = await backend.submitReview('b', rating: 4, comment: '  Хорошо  ');
    expect((r.rating, r.comment), (4, 'Хорошо'));
    expect((await backend.review('b'))?.rating, 4);
    await expectLater(backend.submitReview('b', rating: 5), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'already_reviewed')));
    final post = server.requests.firstWhere((q) => q.method == 'POST' && q.url.path.endsWith('/review'));
    expect(jsonDecode(post.body), {'rating': 4, 'comment': 'Хорошо'});
  });

  test('photos: only server-confirmed uploads are listed; the view URL is requested per photo from the consumer endpoint', () async {
    final l = await backend.photos('b');
    expect(l.map((p) => p.id), ['p1']);
    expect(await backend.photoViewUrl('b', 'p1'), 'https://r2.test/p1?sig=1');
    expect(server.requests.last.url.path, '/api/v1/booking-requests/b/photos/p1/view');
  });

  test('completion: 404 completion_not_confirmed means "not yet"; confirming is a POST without a body and is then visible', () async {
    expect(await backend.completionConfirmed('b'), isFalse);
    await backend.confirmCompletion('b');
    expect(await backend.completionConfirmed('b'), isTrue);
    final post = server.requests.firstWhere((q) => q.method == 'POST' && q.url.path.endsWith('/confirm-completion'));
    expect(post.url.path, '/api/v1/booking-requests/b/confirm-completion');
    expect(post.body, isEmpty);
  });

  test('completion: an open report is refused with dispute_open', () async {
    server.disputes.add({'id': 'd1', 'status': 'open'});
    await expectLater(backend.confirmCompletion('b'), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'dispute_open')));
  });

  test('review: other errors are not mistaken for "no review"', () async {
    server.forceStatus = 500;
    server.forceBody = '{"code":"internal_error","message":"x"}';
    await expectLater(backend.review('b'), throwsA(isA<BookingApiException>()));
  });

  test('disputes: reasons use the wire names, a second open dispute is refused with dispute_open', () async {
    expect(await backend.disputes('b'), isEmpty);
    final d = await backend.openDispute('b', reason: DisputeReason.noShow, description: '  Не приехал ');
    expect((d.reason, d.description, d.status), (DisputeReason.noShow, 'Не приехал', DisputeStatus.open));
    final post = server.requests.firstWhere((q) => q.method == 'POST' && q.url.path.endsWith('/disputes'));
    expect(jsonDecode(post.body), {'reason': 'no_show', 'description': 'Не приехал'});
    expect((await backend.disputes('b')).single.id, 'd1');
    await expectLater(backend.openDispute('b', reason: DisputeReason.other, description: 'x'), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'dispute_open')));
  });
}
