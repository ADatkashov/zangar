import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/admin/admin_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/clients/client_directory_api.dart';

class _Wire {
  _Wire(this.status, this.body);
  final int status;
  final Object? body;
  final requests = <http.Request>[];

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final r = build() as http.Request;
    requests.add(r);
    return http.Response(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  }
}

const _op = {
  'subject': 's1',
  'displayName': 'Aigerim S.',
  'role': 'support',
  'active': true,
  'invitedBy': 'boot',
  'createdAt': '2026-12-22T10:00:00.123Z',
  'updatedAt': '2026-12-22T10:00:00.123Z',
  'deactivatedAt': null,
};

void main() {
  test('me and list parse roles, permissions and bootstrap subjects', () async {
    final w = _Wire(200, {
      'subject': 'x',
      'role': null,
      'bootstrap': false,
      'permissions': <String>[],
    });
    final api = HttpAdminApi(baseUrl: 'https://h', send: w.send);
    final me = await api.me();
    expect(me.role, isNull);
    expect(me.permissions, isEmpty);
    final w2 = _Wire(200, {
      'total': 1,
      'items': [_op],
      'bootstrapSubjects': ['boot'],
    });
    final page = await HttpAdminApi(baseUrl: 'https://h', send: w2.send)
        .list(role: 'support', active: true, q: 'ai');
    expect(page.items.single.displayName, 'Aigerim S.');
    expect(page.items.single.deactivatedAt, isNull);
    expect(page.bootstrapSubjects, ['boot']);
    final uri = w2.requests.single.url;
    expect(uri.path, '/api/v1/control/admins');
    expect(uri.queryParameters, containsPair('role', 'support'));
    expect(uri.queryParameters, containsPair('active', 'true'));
  });

  test('writes send trimmed JSON to the right endpoints', () async {
    final w = _Wire(200, _op);
    final api = HttpAdminApi(baseUrl: 'https://h', send: w.send);
    await api.invite(subject: ' s1 ', displayName: ' Aigerim S. ', role: 'support');
    await api.changeRole('s 1', 'finance', reason: ' moved ');
    await api.deactivate('s1');
    await api.activate('s1', reason: '');
    expect(w.requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/v1/control/admins',
      'PUT /api/v1/control/admins/s%201/role',
      'POST /api/v1/control/admins/s1/deactivate',
      'POST /api/v1/control/admins/s1/activate',
    ]);
    expect(jsonDecode(w.requests[0].body), {
      'subject': 's1',
      'displayName': 'Aigerim S.',
      'role': 'support',
    });
    expect(jsonDecode(w.requests[1].body), {'role': 'finance', 'reason': 'moved'});
    expect(jsonDecode(w.requests[3].body), <String, dynamic>{});
  });

  test('audit log parses before/after and sends filters', () async {
    final w = _Wire(200, {
      'total': 1,
      'items': [
        {
          'id': 7,
          'actorSubject': 'boot',
          'actorRole': 'super_admin',
          'action': 'operator.role_changed',
          'targetType': 'operator',
          'targetId': 's1',
          'before': {'role': 'support', 'active': true},
          'after': {'role': 'finance', 'active': true},
          'reason': null,
          'createdAt': '2026-12-22T10:00:00Z',
        },
      ],
    });
    final page = await HttpAdminApi(baseUrl: 'https://h', send: w.send).auditLog(
      action: 'operator.role_changed',
      from: DateTime.utc(2026, 12, 1),
    );
    expect(page.items.single.before!['role'], 'support');
    expect(page.items.single.reason, isNull);
    final q = w.requests.single.url.queryParameters;
    expect(q['action'], 'operator.role_changed');
    expect(q['from'], '2026-12-01T00:00:00.000Z');
  });

  test('forbidden surfaces as a typed API exception', () async {
    final w = _Wire(403, {'code': 'forbidden', 'message': 'Access denied'});
    final api = HttpAdminApi(baseUrl: 'https://h', send: w.send);
    expect(api.list(), throwsA(isA<ControlApiException>()));
  });

  test('client overview and pages parse; addresses and feedback paths', () async {
    final w = _Wire(200, {
      'subject': 'c1',
      'displayName': null,
      'orders': {
        'total': 2,
        'byStatus': {'completed': 1, 'pending': 1},
        'firstOrderAt': '2026-12-01T10:00:00Z',
        'lastOrderAt': '2026-12-02T10:00:00Z',
      },
      'reviews': {'total': 1, 'published': 0, 'averageRating': 4.5},
      'disputes': {'total': 1, 'open': 1},
      'block': {
        'reason': 'fake',
        'blockedAt': '2026-12-03T10:00:00Z',
        'blockedBy': 'op',
      },
    });
    final api = HttpClientDirectoryApi(baseUrl: 'https://h', send: w.send);
    final o = await api.overview('c 1');
    expect(o.displayName, isNull);
    expect(o.ordersByStatus['pending'], 1);
    expect(o.averageRating, 4.5);
    expect(o.block!.reason, 'fake');
    expect(w.requests.single.url.path, '/api/v1/control/clients/c%201');

    final wf = _Wire(200, {
      'kind': 'disputes',
      'total': 1,
      'reviews': <Object>[],
      'disputes': [
        {
          'id': 'd1',
          'orderNumber': 'Z-1',
          'reason': 'price',
          'status': 'open',
          'createdAt': '2026-12-02T10:00:00Z',
          'resolvedAt': null,
        },
      ],
    });
    final d = await HttpClientDirectoryApi(baseUrl: 'https://h', send: wf.send).disputes('c1');
    expect(d.items.single.resolvedAt, isNull);
    expect(wf.requests.single.url.queryParameters['kind'], 'disputes');
  });

  test('block sends a trimmed reason; unblock accepts 204', () async {
    final w = _Wire(200, {
      'reason': 'fake',
      'blockedAt': '2026-12-03T10:00:00Z',
      'blockedBy': 'op',
    });
    final api = HttpClientDirectoryApi(baseUrl: 'https://h', send: w.send);
    final b = await api.block('c1', (reason: '  fake ', partyNote: null, expiresAt: null));
    expect(b.blockedBy, 'op');
    expect(jsonDecode(w.requests.single.body), {'reason': 'fake'});
    final w2 = _Wire(204, null);
    await HttpClientDirectoryApi(baseUrl: 'https://h', send: w2.send).unblock('c1', reason: 'ok');
    expect(w2.requests.single.url.path, '/api/v1/control/clients/c1/unblock');
  });
}
