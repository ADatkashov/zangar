import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/dispute_cases_api.dart';

Map<String, dynamic> _detail({String status = 'open', int refunded = 0}) => {
  'id': 'd1',
  'bookingId': 'b1',
  'orderNumber': 'Z-1',
  'serviceTitle': 'Розетка',
  'partnerName': 'Компания',
  'specialistName': null,
  'clientSubject': 'cl-1',
  'reason': 'quality',
  'description': 'Не работает',
  'status': status,
  'resolution': null,
  'resolvedByName': null,
  'createdAt': '2026-12-23T10:00:00Z',
  'resolvedAt': null,
  'orderStatus': 'completed',
  'payment': {
    'intentId': 'p1',
    'status': 'succeeded',
    'amountTenge': 15000,
    'refundedTenge': refunded,
    'refundableTenge': 15000 - refunded,
    'currency': 'KZT',
  },
  'messages': 2,
  'evidence': [
    {
      'photoId': 'ph1',
      'messageId': 'm1',
      'authorRole': 'consumer',
      'contentType': 'image/jpeg',
      'sizeBytes': 10,
      'createdAt': '2026-12-23T10:05:00Z',
    },
  ],
  'clientDisputes': 1,
  'partnerDisputes': 3,
};

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test(
    'page sends filters and oldest-first sort, parses counts and rows',
    () async {
      final log = <http.Request>[];
      final api = HttpDisputeCasesApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          log.add(build() as http.Request);
          return _json({
            'total': 1,
            'counts': {'open': 1, 'resolved': 4, 'rejected': 2, 'cancelled': 0},
            'items': [
              {
                'id': 'd1',
                'bookingId': 'b1',
                'orderNumber': 'Z-1',
                'serviceTitle': 'Розетка',
                'partnerName': 'Компания',
                'reason': 'quality',
                'status': 'open',
                'descriptionPreview': 'Не работает',
                'createdAt': '2026-12-23T10:00:00Z',
                'resolvedAt': null,
                'ageHours': 5,
                'messages': 2,
                'photos': 1,
              },
            ],
          });
        },
      );
      final p = await api.page(status: 'open', q: ' Z-1 ', oldestFirst: true);
      expect(p.counts.resolved, 4);
      expect(p.items.single.ageHours, 5);
      expect(log.single.url.path, '/api/v1/control/dispute-cases');
      expect(log.single.url.queryParameters, {
        'status': 'open',
        'q': 'Z-1',
        'sort': 'oldest',
        'limit': '20',
        'offset': '0',
      });
    },
  );

  test(
    'detail parses payment and evidence; decide sends key and refund',
    () async {
      final log = <http.Request>[];
      final api = HttpDisputeCasesApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          final r = build() as http.Request;
          log.add(r);
          if (r.method == 'GET') return _json(_detail());
          return _json({
            'dispute': _detail(status: 'resolved', refunded: 6000),
            'refundedTenge': 6000,
            'replayed': true,
          });
        },
      );
      final d = await api.detail('d1');
      expect(d.payment?.refundableTenge, 15000);
      expect(d.evidence.single.photoId, 'ph1');
      expect(d.partnerDisputes, 3);
      final r = await api.decide(
        'd1',
        idempotencyKey: 'key-1',
        outcome: 'resolved',
        resolution: ' Возврат ',
        refundTenge: 6000,
      );
      expect(r.replayed, isTrue);
      expect(r.dispute.payment?.refundedTenge, 6000);
      expect(log.last.url.path, '/api/v1/control/dispute-cases/d1/decision');
      expect(log.last.headers['Idempotency-Key'], 'key-1');
      expect(jsonDecode(log.last.body), {
        'outcome': 'resolved',
        'resolution': 'Возврат',
        'refundTenge': 6000,
      });
    },
  );
}
