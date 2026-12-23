import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/marketing/promo_edit_api.dart';

void main() {
  test(
    'update sends the whole editable set; unlimited stays explicit null',
    () async {
      final log = <http.Request>[];
      final api = HttpPromoEditApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          log.add(build() as http.Request);
          return http.Response(
            jsonEncode({'id': 'p1', 'code': 'SALE', 'active': true}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        },
      );
      final out = await api.update(
        'p1',
        PromoEdit(
          kind: 'percent',
          value: 15,
          startsAt: DateTime.utc(2026, 12, 1),
          endsAt: DateTime.utc(2026, 12, 31),
          totalLimit: 8,
          stackable: false,
        ),
      );
      expect(out['code'], 'SALE');
      expect(log.single.method, 'PUT');
      expect(log.single.url.path, '/api/v1/control/marketing/promos/p1');
      final body = jsonDecode(log.single.body) as Map<String, dynamic>;
      expect(body['totalLimit'], 8);
      expect(
        body.containsKey('budgetTenge') && body['budgetTenge'] == null,
        isTrue,
      );
      expect(body['startsAt'], '2026-12-01T00:00:00.000Z');
      expect(body.containsKey('audienceRule'), isFalse);
    },
  );

  test('activate, reorder and a locked promo error', () async {
    final log = <http.Request>[];
    final api = HttpPromoEditApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final r = build() as http.Request;
        log.add(r);
        if (r.url.path.endsWith('/order')) {
          return http.Response(
            jsonEncode(['b2', 'b1']),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (r.method == 'PUT') {
          return http.Response(
            jsonEncode({'code': 'promo_locked'}),
            409,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({'id': 'p1', 'active': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      },
    );
    expect((await api.activate('p1'))['active'], true);
    expect(log.single.url.path, '/api/v1/control/marketing/promos/p1/activate');
    expect(await api.reorderBanners(['b2', 'b1']), ['b2', 'b1']);
    expect(jsonDecode(log.last.body), {
      'ids': ['b2', 'b1'],
    });
    expect(
      api.update(
        'p1',
        PromoEdit(
          kind: 'fixed',
          value: 1,
          startsAt: DateTime.utc(2026),
          endsAt: DateTime.utc(2027),
        ),
      ),
      throwsA(
        isA<ControlApiException>().having(
          (e) => e.code,
          'code',
          'promo_locked',
        ),
      ),
    );
  });
}
