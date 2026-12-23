import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/order_actions/order_actions_api.dart';

void main() {
  test('cancel sends the idempotency key, trimmed reason and parses replay', () async {
    final log = <http.Request>[];
    final api = HttpOrderActionsApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        log.add(build() as http.Request);
        return http.Response(
          jsonEncode({
            'orderId': 'o1',
            'action': 'cancel',
            'status': 'cancelled',
            'slotStart': '2026-12-30T10:00:00+05:00',
            'replayed': true,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      },
    );
    final r = await api.cancel(
      'o1',
      idempotencyKey: 'cancel-key-1',
      category: 'other',
      reason: '  Duplicate order ',
    );
    expect(r.replayed, isTrue);
    expect(r.status, 'cancelled');
    expect(log.single.url.path, '/api/v1/control/booking-requests/o1/cancel');
    expect(log.single.headers['Idempotency-Key'], 'cancel-key-1');
    expect(jsonDecode(log.single.body), {
      'category': 'other',
      'reason': 'Duplicate order',
    });
  });

  test('communications parses items and the truncated flag', () async {
    final api = HttpOrderActionsApi(
      baseUrl: 'https://hs.test',
      send: (build) async => http.Response(
        jsonEncode({
          'orderId': 'o1',
          'truncated': true,
          'items': [
            {
              'kind': 'internal_note',
              'at': '2026-12-23T10:00:00Z',
              'actorRole': 'control',
              'action': 'note',
              'text': 'Called',
            },
            {
              'kind': 'order_event',
              'at': '2026-12-23T09:00:00Z',
              'actorRole': 'consumer',
              'action': 'create',
              'text': null,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    final f = await api.communications('o1');
    expect(f.truncated, isTrue);
    expect(f.items.first.text, 'Called');
    expect(f.items.last.text, isNull);
  });
}
