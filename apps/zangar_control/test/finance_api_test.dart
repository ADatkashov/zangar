import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/finance/finance_api.dart';

const _payment = {
  'intentId': 'p1',
  'orderId': 'o1',
  'orderNumber': 'Z-1',
  'serviceTitle': 'Смеситель',
  'partnerId': 'c1',
  'partnerName': 'Компания',
  'status': 'partially_refunded',
  'provider': 'mock',
  'amountTenge': 15000,
  'commissionTenge': 1500,
  'refundedTenge': 4000,
  'currency': 'KZT',
  'createdAt': '2026-12-23T10:00:00Z',
};

const _refund = {
  'eventId': 'e1',
  'intentId': 'p1',
  'orderNumber': 'Z-1',
  'serviceTitle': 'Смеситель',
  'partnerName': 'Компания',
  'amountTenge': 4000,
  'actorName': 'Айгуль',
  'reason': 'Скидка',
  'createdAt': '2026-12-23T11:00:00Z',
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('payments sends only set filters and parses summary and rows', () async {
    final log = <http.Request>[];
    final api = HttpFinanceApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        log.add(build() as http.Request);
        return _json({
          'total': 1,
          'summary': {
            'payments': 1,
            'capturedTenge': 15000,
            'commissionTenge': 1500,
            'refundedTenge': 4000,
            'byStatus': [
              {'status': 'partially_refunded', 'count': 1},
            ],
          },
          'items': [_payment],
        });
      },
    );
    final page = await api.payments(
      status: 'succeeded',
      q: '  Z-1 ',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 23),
      limit: 10,
      offset: 20,
    );
    expect(page.total, 1);
    expect(page.summary.byStatus['partially_refunded'], 1);
    expect(page.items.single.refundedTenge, 4000);
    expect(log.single.url.path, '/api/v1/control/finance/payments');
    expect(log.single.url.queryParameters, {
      'status': 'succeeded',
      'q': 'Z-1',
      'from': '2026-12-01',
      'to': '2026-12-23',
      'limit': '10',
      'offset': '20',
    });
  });

  test(
    'refund sends the idempotency key, trimmed reason and optional amount',
    () async {
      final log = <http.Request>[];
      final api = HttpFinanceApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          log.add(build() as http.Request);
          return _json({
            'payment': _payment,
            'clientSubject': 'cl-1',
            'partnerPayableTenge': 9900,
            'platformCommissionTenge': 1100,
            'refundableTenge': 11000,
            'settlement': [
              {
                'kind': 'partner_payable',
                'amountTenge': 13500,
                'createdAt': '2026-12-23T10:00:00Z',
              },
            ],
            'refunds': [_refund],
          });
        },
      );
      final d = await api.refund(
        'p1',
        idempotencyKey: 'k-uuid',
        reason: ' Скидка ',
        amountTenge: 4000,
      );
      expect(d.refundableTenge, 11000);
      expect(d.refunds.single.actorName, 'Айгуль');
      expect(log.single.method, 'POST');
      expect(log.single.headers['Idempotency-Key'], 'k-uuid');
      expect(jsonDecode(log.single.body), {
        'reason': 'Скидка',
        'amountTenge': 4000,
      });
      await api.refund('p1', idempotencyKey: 'k2', reason: 'Полный');
      expect(jsonDecode(log[1].body), {'reason': 'Полный'});
    },
  );

  test('payouts and payout detail parse accruals', () async {
    final api = HttpFinanceApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final r = build() as http.Request;
        const row = {
          'partnerId': 'c1',
          'partnerName': 'Компания',
          'payableTenge': 13500,
          'clawbackTenge': 3600,
          'netTenge': 9900,
          'legs': 2,
          'lastAt': '2026-12-23T11:00:00Z',
        };
        if (r.url.path.endsWith('/payouts')) {
          return _json({
            'total': 1,
            'payableTenge': 13500,
            'clawbackTenge': 3600,
            'netTenge': 9900,
            'items': [row],
          });
        }
        return _json({
          'partner': row,
          'legsTotal': 2,
          'legs': [
            {
              'id': 'l1',
              'kind': 'partner_clawback',
              'amountTenge': 3600,
              'createdAt': '2026-12-23T11:00:00Z',
              'orderNumber': 'Z-1',
            },
          ],
        });
      },
    );
    final list = await api.payouts();
    expect(list.items.single.netTenge, 9900);
    final d = await api.payout('c1');
    expect(d.legs.single.kind, 'partner_clawback');
    expect(d.legsTotal, 2);
  });

  test(
    'refunds page and CSV export read headers; errors carry the problem code',
    () async {
      final api = HttpFinanceApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          final r = build() as http.Request;
          if (r.url.path.endsWith('/refunds')) {
            return _json({
              'total': 1,
              'refundedTenge': 4000,
              'items': [_refund],
            });
          }
          if (r.url.queryParameters['kind'] == 'bogus') {
            return _json({
              'code': 'validation_failed',
              'correlationId': 'c-9',
            }, 400);
          }
          return http.Response(
            'a,b\r\n',
            200,
            headers: {
              'content-disposition':
                  'attachment; filename="payments-all_all.csv"',
              'x-report-rows': '1',
              'x-report-truncated': 'true',
            },
          );
        },
      );
      expect((await api.refunds()).refundedTenge, 4000);
      final x = await api.export('payments');
      expect(
        (x.filename, x.rows, x.truncated),
        ('payments-all_all.csv', 1, true),
      );
      expect(
        api.export('bogus'),
        throwsA(
          isA<ControlApiException>().having(
            (e) => e.code,
            'code',
            'validation_failed',
          ),
        ),
      );
    },
  );
}
