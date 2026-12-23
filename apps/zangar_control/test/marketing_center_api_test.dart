import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/marketing/marketing_center_api.dart';

HttpMarketingCenterApi _api(
  Map<String, Object?> body,
  List<http.Request> log,
) => HttpMarketingCenterApi(
  baseUrl: 'https://hs.test',
  send: (build) async {
    log.add(build() as http.Request);
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  },
);

void main() {
  test('promos sends only non-blank filters with bounded paging', () async {
    final log = <http.Request>[];
    final page = await _api({
      'items': [
        {
          'id': 'p1',
          'code': 'HOME10',
          'kind': 'percent',
          'value': 10,
          'audienceRule': 'any',
          'serviceCode': null,
          'minOrderTenge': 10000,
          'totalLimit': null,
          'perUserLimit': 1,
          'used': 3,
          'budgetTenge': null,
          'spentTenge': 0,
          'startsAt': '2026-12-15T00:00:00+05:00',
          'endsAt': '2026-12-31T23:59:00+05:00',
          'status': 'active',
        },
      ],
      'total': 24,
      'counts': {'active': 16, 'scheduled': 3, 'completed': 4, 'disabled': 1},
      'offset': 0,
      'limit': 8,
    }, log).promos(status: 'active', q: ' home ', limit: 8);
    expect(log.single.url.path, '/api/v1/control/marketing/promos/page');
    expect(log.single.url.queryParameters, {
      'status': 'active',
      'q': 'home',
      'offset': '0',
      'limit': '8',
    });
    expect(page.total, 24);
    expect(page.counts['active'], 16);
    expect(page.items.single.code, 'HOME10');
    expect(page.items.single.totalLimit, isNull);
    expect(page.items.single.endsAt, DateTime(2026, 12, 31, 23, 59));
  });

  test('dashboard keeps unavailable metrics and null conversion honest', () async {
    final log = <http.Request>[];
    final d = await _api({
      'kpis': {
        'impressions': {'value': 100, 'previous': 80},
        'clicks': {'value': 0, 'previous': 0},
        'marketingOrders': {'value': 2, 'previous': 1},
        'promoUses': {'value': 1, 'previous': 0},
        'conversionBps': null,
        'previousConversionBps': null,
      },
      'series': [
        {'day': '2026-12-01', 'impressions': 5, 'clicks': 1, 'orders': 0},
      ],
      'sources': [
        {'key': 'promo', 'orders': 2},
      ],
      'banners': [
        {
          'id': 'b1',
          'title': 'Ремонт',
          'hasImage': true,
          'impressions': 10,
          'clicks': 2,
          'ctrBps': 2000,
        },
      ],
      'activities': [
        {
          'at': '2026-12-13T14:20:00+05:00',
          'type': 'campaign',
          'title': 'Запуск',
          'result': 'approve',
        },
      ],
      'unavailable': [
        {'metric': 'adSpend', 'reason': 'no ingestion'},
      ],
    }, log).dashboard(from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2026, 12, 31));
    expect(log.single.url.queryParameters.keys, containsAll(['from', 'to']));
    expect(d.conversionBps, isNull);
    expect(d.impressions, (value: 100, previous: 80));
    expect(d.sources, {'promo': 2});
    expect(d.banners.single.ctrBps, 2000);
    expect(d.unavailable.single.metric, 'adSpend');
  });

  test('campaign and mailing pages carry totals', () async {
    final log = <http.Request>[];
    final c = await _api({
      'page': {
        'items': [
          {
            'id': 'c1',
            'name': 'Весна',
            'objective': 'retention',
            'channel': 'push',
            'status': 'DRAFT',
            'approvalStatus': 'not_submitted',
            'startsAt': null,
            'endsAt': null,
            'budgetTotalTenge': 50000,
            'spentTenge': 0,
            'views': 0,
            'orders': 0,
          },
        ],
        'total': 1,
        'counts': {'DRAFT': 1},
        'offset': 0,
        'limit': 20,
      },
      'totals': {'budgetTotalTenge': 50000, 'spentTenge': 0},
    }, log).campaigns(channel: 'push');
    expect(c.page.items.single.startsAt, isNull);
    expect(c.budgetTotalTenge, 50000);
    final m = await _api({
      'page': {
        'items': [
          {
            'id': 'c1',
            'name': 'Весна',
            'channel': 'push',
            'status': 'ACTIVE',
            'approvalStatus': 'approved',
            'startsAt': '2026-12-15T10:00:00+05:00',
            'audience': 'Клиенты Алматы',
            'sent': 10,
            'failed': 1,
            'noDevice': 2,
            'opened': 4,
            'deliverable': true,
          },
        ],
        'total': 1,
        'counts': {'push': 1},
        'offset': 0,
        'limit': 20,
      },
      'totals': {'sent': 10, 'failed': 1, 'opened': 4, 'openRateBps': 4000},
      'unavailable': ['delivered'],
    }, log).mailings();
    expect(m.page.items.single.deliverable, isTrue);
    expect(m.openRateBps, 4000);
    expect(m.unavailable, ['delivered']);
  });
}
