import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

void main() {
  late List<http.Request> sent;
  late Object answer;
  late BeautyControlApi api;

  setUp(() {
    sent = [];
    answer = <String, Object?>{};
    api = BeautyControlApi(
      baseUrl: 'https://beauty.test',
      send: (build) async {
        sent.add(build() as http.Request);
        return http.Response(jsonEncode(answer), 200);
      },
    );
  });

  test('operator, permissions and bootstrap subjects', () async {
    answer = {'subject': 's', 'role': 'support', 'permissions': ['ORDERS_READ']};
    final me = await api.me();
    expect(me.permissions, {BeautyPerm.ordersRead});
    answer = {
      'total': 0,
      'items': <Object>[],
      'hasNext': false,
      'bootstrapSubjects': ['root'],
    };
    final operators = await api.operators();
    expect(operators.bootstrap, ['root']);
    expect(sent.last.url.path, '/api/v1/control/admins');
  });

  test('client blocks: list, block with a reason, unblock without a body', () async {
    final block = {'subject': 'c-1', 'reason': 'r', 'blockedAt': '2026-12-28T10:00:00Z', 'blockedBy': 'op'};
    answer = {'total': 1, 'items': [block], 'hasNext': false};
    expect((await api.blockedClients(page: 1)).items.single.subject, 'c-1');
    expect(sent.last.url.toString(), 'https://beauty.test/api/v1/control/clients/blocked?page=1&size=20');
    answer = block;
    await api.blockClient('c-1', 'r');
    expect((sent.last.method, sent.last.url.path), ('POST', '/api/v1/control/clients/c-1/block'));
    expect(jsonDecode(sent.last.body), {'reason': 'r'});
    await api.unblockClient('c-1');
    expect((sent.last.method, sent.last.url.path, sent.last.body), ('POST', '/api/v1/control/clients/c-1/unblock', ''));
  });

  test('registries send their filters and dates, and leave out unset ones', () async {
    answer = {'total': 0, 'items': <Object>[], 'hasNext': false};
    await api.appointments(salonId: 'p1', status: 'pending', from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 9));
    expect(sent.last.url.queryParameters,
        {'partnerId': 'p1', 'status': 'pending', 'from': '2026-12-01', 'to': '2026-12-09', 'page': '0', 'size': '20'});
    await api.salons();
    expect(sent.last.url.queryParameters, {'page': '0', 'size': '20'});
    await api.reviews(published: false);
    expect(sent.last.url.queryParameters['published'], 'false');
  });

  test('writes go to the documented paths with their bodies', () async {
    await api.suspend(BeautyModerated.services, 'v1', 'why');
    await api.restore(BeautyModerated.specialists, 'm1');
    await api.setReviewPublished('r1', true);
    await api.changeOperatorRole('a/b', 'finance');
    await api.setOperatorActive('u', false, reason: 'left');
    expect([for (final r in sent) '${r.method} ${r.url.path}'], [
      'POST /api/v1/control/services/v1/suspend',
      'POST /api/v1/control/specialists/m1/restore',
      'PUT /api/v1/control/reviews/r1/publication',
      'PUT /api/v1/control/admins/a%2Fb/role',
      'POST /api/v1/control/admins/u/deactivate',
    ]);
    expect(jsonDecode(sent.first.body), {'reason': 'why'});
    expect(jsonDecode(sent.last.body), {'reason': 'left'});
  });
}
