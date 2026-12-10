import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/address_book.dart';

/// The checkout's wire contract (api/openapi.yaml 1.22.0), checked against a scripted transport.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) answer;
  late HttpBackend backend;

  http.Response ok(Object? body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
  http.Response problem(int status, String code) => http.Response(jsonEncode({'code': code, 'message': code}), status, headers: {'content-type': 'application/json'});

  setUp(() {
    sent = [];
    answer = (_) => ok({});
    backend = HttpBackend(
      baseUrl: 'https://api.test',
      send: (build) async {
        final r = build() as http.Request;
        sent.add(r);
        return answer(r);
      },
    );
  });

  const offer = ServiceOffer(id: 's1', title: 'Электрик', summary: '', priceFromTenge: 8000, masterName: 'M', city: 'almaty');
  BookingDraft draft({String note = 'Не работает розетка', String? id = 'abc'}) => BookingDraft(
        service: offer,
        slot: DateTime(2026, 12, 3, 14),
        street: 'ул. Абая 1',
        apartment: '12',
        comment: note,
        urgent: true,
        materialsNeeded: true,
        latitude: 43.24,
        longitude: 76.9,
        entrance: '2',
        floor: '5',
        addressComment: 'домофон',
        photoIds: const ['p1', 'p2'],
        checkoutId: id,
      );

  Map<String, Object?> bookingJson() => {
        'id': 'b1',
        'serviceId': 's1',
        'slot': '2026-12-03T14:00:00+05:00',
        'street': 'ул. Абая 1',
        'apartment': '12',
        'status': 'pending',
        'orderNumber': 'Z-100001',
        'priceType': 'from',
        'priceFrom': 8000,
        'currency': 'KZT',
        'photoCount': 2,
        'urgent': true,
        'materialsNeeded': true,
      };

  test('submit sends every checkout field, never a price, and the Idempotency-Key of this checkout', () async {
    answer = (_) => ok(bookingJson(), 201);
    final r = await backend.submit(draft());
    final req = sent.single;
    expect(req.method, 'POST');
    expect(req.url.path, '/api/v1/booking-requests');
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    expect(body['serviceId'], 's1');
    expect(body['slot'], '2026-12-03T14:00:00+05:00');
    expect(body['note'], 'Не работает розетка');
    expect(body['urgent'], true);
    expect(body['materialsNeeded'], true);
    expect(body['latitude'], 43.24);
    expect(body['longitude'], 76.9);
    expect(body['entrance'], '2');
    expect(body['floor'], '5');
    expect(body['addressComment'], 'домофон');
    expect(body['photoIds'], ['p1', 'p2']);
    expect(body.keys.where((k) => k.toLowerCase().contains('price') || k.toLowerCase().contains('amount')), isEmpty, reason: 'the server takes the price from the service');
    expect(req.headers['Idempotency-Key'], startsWith('cl-abc-'));
    expect(r.orderNumber, 'Z-100001');
    expect(r.priceType, 'from');
    expect(r.priceFromTenge, 8000);
    expect(r.photoCount, 2);
    expect(r.status, BookingStatus.pending);
  });

  test('the same content replays under the same key; edited content is a different request; another checkout is a new order', () async {
    answer = (_) => ok(bookingJson(), 201);
    await backend.submit(draft());
    await backend.submit(draft());
    await backend.submit(draft(note: 'Другое описание'));
    await backend.submit(draft(id: 'zzz'));
    final keys = sent.map((r) => r.headers['Idempotency-Key']).toList();
    expect(keys[0], keys[1]);
    expect(keys[2], isNot(keys[0]));
    expect(keys[3], isNot(keys[0]));
  });

  test('409 slot_taken is SlotTaken; 422 and 5xx surface as BookingApiException with the problem code', () async {
    answer = (_) => problem(409, 'slot_taken');
    await expectLater(backend.submit(draft()), throwsA(isA<SlotTaken>()));
    answer = (_) => problem(422, 'address_outside_city');
    await expectLater(backend.submit(draft()), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'address_outside_city')));
    answer = (_) => problem(503, 'unavailable');
    await expectLater(backend.submit(draft()), throwsA(isA<BookingApiException>().having((e) => e.status, 'status', 503)));
  });

  test('photos: reserve, confirm, delete and a fresh view URL use the consumer endpoints', () async {
    answer = (r) => switch ((r.method, r.url.path)) {
          ('POST', '/api/v1/me/order-photos') => ok({'photo': {'id': 'p1'}, 'uploadUrl': 'https://storage.test/put', 'expiresAt': '2026-12-03T10:00:00Z'}, 201),
          ('GET', '/api/v1/me/order-photos/p1/view') => ok({'url': 'https://storage.test/get', 'expiresAt': 'x'}),
          ('DELETE', _) => http.Response('', 204),
          _ => ok({'id': 'p1'}),
        };
    final t = await backend.reservePhoto('image/jpeg', 1234);
    expect((t.id, t.uploadUrl), ('p1', 'https://storage.test/put'));
    expect(jsonDecode(sent.last.body), {'contentType': 'image/jpeg', 'sizeBytes': 1234});
    await backend.confirmPhoto('p1');
    expect(sent.last.url.path, '/api/v1/me/order-photos/p1/confirm');
    expect(await backend.photoUrl('p1'), 'https://storage.test/get');
    await backend.deletePhoto('p1');
    expect(sent.last.method, 'DELETE');
    answer = (_) => problem(409, 'photo_limit');
    await expectLater(backend.reservePhoto('image/png', 1), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'photo_limit')));
  });

  test('geo: city bounds, search and reverse; "no address here" is null, every other failure is thrown', () async {
    answer = (r) => switch (r.url.path) {
          '/api/v1/me/geo/city' => ok({'city': 'almaty', 'centerLatitude': 43.2, 'centerLongitude': 76.9, 'south': 43.1, 'west': 76.7, 'north': 43.4, 'east': 77.1}),
          '/api/v1/me/geo/search' => ok([{'label': 'ул. Абая 1, Алматы', 'street': 'ул. Абая 1', 'latitude': 43.24, 'longitude': 76.9}]),
          _ => ok({'label': 'ул. Абая 2', 'street': 'ул. Абая 2', 'latitude': 43.25, 'longitude': 76.91}),
        };
    final c = await backend.cityBounds('almaty');
    expect(c.contains(43.25, 76.9), isTrue);
    expect(c.contains(51.1, 71.4), isFalse);
    final found = await backend.searchAddress('Абая', city: 'almaty', lang: 'ru');
    expect(found.single.street, 'ул. Абая 1');
    expect(sent.last.url.queryParameters, {'q': 'Абая', 'city': 'almaty', 'lang': 'ru'});
    expect((await backend.reverse(43.25, 76.91, city: 'almaty', lang: 'kk'))!.street, 'ул. Абая 2');
    expect(sent.last.url.queryParameters['lang'], 'kk');
    answer = (_) => problem(404, 'address_not_found');
    expect(await backend.reverse(43.25, 76.91, city: 'almaty', lang: 'ru'), isNull);
    answer = (_) => problem(502, 'geocoder_unavailable');
    await expectLater(backend.reverse(43.25, 76.91, city: 'almaty', lang: 'ru'), throwsA(isA<BookingApiException>()));
    answer = (_) => problem(422, 'address_outside_city');
    await expectLater(backend.reverse(51, 71, city: 'almaty', lang: 'ru'), throwsA(isA<BookingApiException>().having((e) => e.code, 'code', 'address_outside_city')));
  });

  test('drafts: 204 is "none", the saved body comes back, save and delete use the service id', () async {
    answer = (_) => http.Response('', 204);
    expect(await backend.loadDraft('s1'), isNull);
    answer = (_) => ok({'description': 'x'});
    expect(await backend.loadDraft('s1'), {'description': 'x'});
    answer = (_) => http.Response('', 204);
    await backend.saveDraft('s1', {'description': 'y'});
    expect(sent.last.method, 'PUT');
    expect(sent.last.url.path, '/api/v1/me/order-drafts/s1');
    expect(jsonDecode(sent.last.body), {'description': 'y'});
    await backend.deleteDraft('s1');
    expect(sent.last.method, 'DELETE');
    answer = (_) => problem(401, 'unauthorized');
    await expectLater(backend.loadDraft('s1'), throwsA(isA<BookingApiException>()));
  });

  test('addresses keep the point and entrance details through the address API', () async {
    answer = (_) => ok({'id': '11111111-1111-4111-8111-111111111111'});
    // Covered through AddressBook in address_sync_test; here only the wire body of the new fields.
    await backend.putAddress(const SavedAddress(id: '11111111-1111-4111-8111-111111111111', label: 'Дом', street: 'ул. Абая 1', apartment: '12', latitude: 43.24, longitude: 76.9, entrance: '2', floor: '5', comment: 'домофон'));
    final body = jsonDecode(sent.last.body) as Map<String, dynamic>;
    expect(body['latitude'], 43.24);
    expect(body['longitude'], 76.9);
    expect(body['entrance'], '2');
    expect(body['floor'], '5');
    expect(body['comment'], 'домофон');
  });
}
