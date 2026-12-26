import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/home/home_api.dart';
import 'package:zangar_control/home/home_models.dart';
import 'package:zangar_control/marketing/banners_api.dart';

typedef _Call = ({String method, Uri url, Object? body});

(HttpHomeManagementApi, List<_Call>) _api(Object? Function(http.Request r) reply, {int status = 200}) {
  final calls = <_Call>[];
  final api = HttpHomeManagementApi(
    baseUrl: 'https://api.test',
    send: (build) async {
      final r = build() as http.Request;
      calls.add((method: r.method, url: r.url, body: r.body.isEmpty ? null : jsonDecode(r.body)));
      final body = reply(r);
      return http.Response(body == null ? '' : jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});
    },
  );
  return (api, calls);
}

Map<String, Object?> _layout({String? city}) => {
  'city': city,
  'overridden': city != null,
  'sections': [
    for (final k in homeSectionKeys)
      {'key': k, 'enabled': true, 'limit': 4, 'startsAt': k == 'offers' ? '2026-12-26T09:00:00Z' : null, 'endsAt': null},
  ],
};

const _offer = {
  'id': 'o1', 'serviceId': 's1', 'serviceTitle': 'T', 'city': 'almaty', 'percent': 10, 'subtitleRu': null,
  'subtitleKk': null, 'subtitleEn': null, 'active': true, 'startsAt': '2026-12-01T00:00:00Z',
  'endsAt': '2026-12-31T00:00:00Z', 'sortOrder': 1, 'partnerAgreement': 'ok', 'basePrice': 1000,
  'discountedPrice': 900, 'currency': 'KZT', 'priceType': 'fixed', 'live': true,
};

Map<String, Object?> _collection() => {
  'id': 'c1', 'section': 'seasonal', 'city': null, 'titleRu': null, 'titleKk': null, 'titleEn': null, 'active': true,
  'startsAt': null, 'endsAt': null, 'sortOrder': 3,
  'services': [
    {'id': 's2', 'title': 'B', 'city': 'almaty', 'active': true},
    {'id': 's1', 'title': 'A', 'city': 'almaty', 'active': false},
  ],
};

void main() {
  test('layout: read, save in display order and reset use the city query', () async {
    final (api, calls) = _api((r) => r.method == 'DELETE' ? null : _layout(city: r.url.queryParameters['city']));
    final common = await api.layout();
    expect(common.overridden, isFalse);
    expect(common.blocks, hasLength(10));
    expect(common.blocks[5].startsAt, DateTime.utc(2026, 12, 26, 9));
    final blocks = common.blocks.reversed.toList();
    final saved = await api.saveLayout(blocks, city: 'almaty');
    expect(saved.overridden, isTrue);
    expect('${calls[0].method} ${calls[0].url}', 'GET https://api.test/api/v1/control/home/sections');
    expect('${calls[1].method} ${calls[1].url}', 'PUT https://api.test/api/v1/control/home/sections?city=almaty');
    final sent = (calls[1].body! as Map)['sections'] as List;
    expect([for (final s in sent) (s as Map)['key']], homeSectionKeys.reversed.toList());
    expect(sent.first, {'key': 'new', 'enabled': true, 'limit': 4, 'startsAt': null, 'endsAt': null});
    expect((sent[4] as Map)['startsAt'], '2026-12-26T09:00:00.000Z');
  });

  test('reset sends DELETE and accepts 204', () async {
    final (api, calls) = _api((_) => null, status: 204);
    await api.resetLayout('almaty');
    expect('${calls.single.method} ${calls.single.url}', 'DELETE https://api.test/api/v1/control/home/sections?city=almaty');
  });

  test('collections: list, create without id and replace with id, services keep their order', () async {
    final (api, calls) = _api((r) => r.method == 'GET' ? [_collection()] : _collection());
    final item = (await api.collections()).single;
    await api.saveCollection(item);
    await api.saveCollection(const HomeCollection(section: 'recommended', city: 'almaty'));
    expect('${calls[1].method} ${calls[1].url.path}', 'PUT /api/v1/control/home/collections/c1');
    expect((calls[1].body! as Map)['serviceIds'], ['s2', 's1']);
    expect('${calls[2].method} ${calls[2].url.path}', 'POST /api/v1/control/home/collections');
    expect(calls[2].body, {
      'section': 'recommended', 'city': 'almaty', 'titleRu': null, 'titleKk': null, 'titleEn': null, 'active': true,
      'startsAt': null, 'endsAt': null, 'sortOrder': 100, 'serviceIds': <String>[],
    });
  });

  test('offers: list, create and replace; prices are never sent', () async {
    final (api, calls) = _api((r) => r.method == 'GET' ? [_offer] : _offer);
    final offer = (await api.offers()).single;
    expect([offer.basePrice, offer.discountedPrice, offer.live], [1000, 900, true]);
    await api.saveOffer(offer.input);
    await api.saveOffer(offer.input, id: 'o1');
    expect('${calls[1].method} ${calls[1].url.path}', 'POST /api/v1/control/home/offers');
    expect('${calls[2].method} ${calls[2].url.path}', 'PUT /api/v1/control/home/offers/o1');
    expect((calls[1].body! as Map).keys, isNot(contains('basePrice')));
    expect((calls[1].body! as Map)['startsAt'], '2026-12-01T00:00:00.000Z');
    expect((calls[1].body! as Map)['partnerAgreement'], 'ok');
  });

  for (final (status, code) in [
    (400, 'validation_failed'),
    (403, 'forbidden'),
    (404, 'city_not_found'),
    (409, 'offer_overlap'),
    (422, 'discount_requires_fixed_price'),
  ]) {
    test('error $status $code keeps the code and correlation id', () async {
      final (api, _) = _api((_) => {'code': code, 'message': 'x', 'correlationId': 'cid-1'}, status: status);
      await expectLater(
        api.offers(),
        throwsA(isA<ControlApiException>()
            .having((e) => e.status, 'status', status)
            .having((e) => e.code, 'code', code)
            .having((e) => e.correlationId, 'correlationId', 'cid-1')),
      );
    });
  }

  test('banner save keeps the publication window and the campaign', () async {
    Map<String, dynamic>? sent;
    final stored = {
      'id': 'b1', 'titleRu': 'a', 'titleKk': 'a', 'titleEn': 'a', 'ctaRu': 'c', 'ctaKk': 'c', 'ctaEn': 'c',
      'actionType': 'catalog', 'startsAt': '2026-12-26T14:00:00+05:00', 'endsAt': null, 'campaignId': 'camp-1',
    };
    final api = HttpBannersApi(
      baseUrl: 'https://api.test',
      send: (build) async {
        final r = build() as http.Request;
        if (r.method == 'PUT') sent = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(r.method == 'GET' ? [stored] : stored), 200);
      },
    );
    await api.saveBanner((await api.banners()).single);
    expect(sent!['startsAt'], '2026-12-26T09:00:00.000Z');
    expect(sent!['endsAt'], isNull);
    expect(sent!['campaignId'], 'camp-1');
  });
}
