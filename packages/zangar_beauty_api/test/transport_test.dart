import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

void main() {
  test('repeats list query values and reports the server error code', () async {
    late Uri seen;
    final api = BeautyTransport(
      baseUrl: 'https://beauty.test',
      send: (build) async {
        seen = build().url;
        return http.Response('{"code":"stale_version"}', 409);
      },
    );
    await expectLater(
      api.call('GET', '/x', query: {'serviceIds': ['a', 'b'], 'skip': null}),
      throwsA(isA<BeautyException>().having((e) => e.code, 'code', 'stale_version')),
    );
    expect(seen.toString(), 'https://beauty.test/api/v1/x?serviceIds=a&serviceIds=b');
  });

  test('a request that never gets an answer is offline', () async {
    final api = BeautyTransport(baseUrl: 'https://beauty.test', send: (_) async => throw http.ClientException('down'));
    await expectLater(api.call('GET', '/x'), throwsA(isA<BeautyException>().having((e) => e.offline, 'offline', true)));
  });

  Map<String, Object?> row(int i) => {
        'id': '$i',
        'appointmentNumber': 'B-$i',
        'status': 'pending',
        'serviceId': 's',
        'serviceTitle': 't',
        'priceFromTenge': 1,
        'durationMinutes': 30,
        'slotStart': '2026-12-29T10:00:00+05:00',
        'slotEnd': '2026-12-29T10:30:00+05:00',
        'version': 1,
      };

  BeautyApi api(List<Object?> Function(int page) pages, List<String> seen) => BeautyApi(
        baseUrl: 'https://beauty.test',
        send: (build) async {
          final url = build().url;
          seen.add(url.query);
          return http.Response(jsonEncode(pages(int.parse(url.queryParameters['page']!))), 200);
        },
      );

  test('appointment pages are followed until a short one', () async {
    final seen = <String>[];
    final list = await api((p) => [for (var i = 0; i < (p == 0 ? 200 : 3); i++) row(p * 200 + i)], seen)
        .appointmentList(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 31));
    expect((list.items.length, list.truncated), (203, false));
    expect(seen, ['from=2026-12-01&to=2026-12-31&page=0&size=200', 'from=2026-12-01&to=2026-12-31&page=1&size=200']);
  });

  test('a server without pages repeats its full list, which is marked truncated', () async {
    final seen = <String>[];
    final list = await api((_) => [for (var i = 0; i < 200; i++) row(i)], seen).appointmentList();
    expect((list.items.length, list.truncated, seen.length), (200, true, 2));
  });

  test('a salon visit is sent once per key; reschedule slots fall back to the public read', () async {
    final seen = <String>[];
    String? key;
    final api = BeautyApi(
      baseUrl: 'https://beauty.test',
      send: (build) async {
        final request = build() as http.Request;
        seen.add('${request.method} ${request.url.path}');
        key ??= request.headers['Idempotency-Key'];
        if (request.method == 'POST') return http.Response(jsonEncode(row(1)), 201);
        if (request.url.path.endsWith('reschedule-slots')) return http.Response('{"code":"not_found"}', 404);
        return http.Response('[{"start":"2026-12-30T10:00:00+05:00","available":true}]', 200);
      },
    );
    final visit = await api.createVisit(key: 'abcdefgh', serviceIds: ['s'], slot: DateTime(2026, 12, 30, 10), clientName: 'A');
    expect(key, 'abcdefgh');
    expect((await api.freeSlots(visit, DateTime(2026, 12, 30))), hasLength(1));
    expect(seen, [
      'POST /api/v1/partner/appointments',
      'GET /api/v1/partner/appointments/1/reschedule-slots',
      'GET /api/v1/catalog/services/s/slots',
    ]);
  });
}
