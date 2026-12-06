import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/partners/partners_api.dart';

HttpPartnersApi api(Future<http.Response> Function(http.Request r) handler, [List<http.Request>? log]) => HttpPartnersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final r = build() as http.Request;
        log?.add(r);
        return handler(r);
      },
    );

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('createPartner posts the trimmed name and subject and accepts 201', () async {
    final log = <http.Request>[];
    final p = await api((r) async => json({'id': 'p1', 'name': 'Мастер Плюс'}, 201), log).createPartner(name: ' Мастер Плюс ', memberSubject: ' sub-1 ');
    expect('${log.single.method} ${log.single.url.path}', 'POST /api/v1/control/partners');
    expect(jsonDecode(log.single.body), {'name': 'Мастер Плюс', 'memberSubject': 'sub-1'});
    expect((p.id, p.name), ('p1', 'Мастер Плюс'));
  });

  test('createSpecialist omits the subject when blank and reads linked', () async {
    final log = <http.Request>[];
    final sp = await api((r) async => json({'id': 's1', 'name': 'Ерлан', 'linked': false, 'active': true}, 201), log).createSpecialist('p1', name: 'Ерлан', memberSubject: '  ');
    expect(log.single.url.path, '/api/v1/control/partners/p1/specialists');
    expect(jsonDecode(log.single.body), {'name': 'Ерлан'});
    expect((sp.id, sp.linked), ('s1', false));
  });

  test('createSpecialist sends the subject when given', () async {
    final log = <http.Request>[];
    final sp = await api((r) async => json({'id': 's2', 'name': 'Ерлан', 'linked': true, 'active': true}, 201), log).createSpecialist('p1', name: 'Ерлан', memberSubject: 'sub-2');
    expect(jsonDecode(log.single.body), {'name': 'Ерлан', 'memberSubject': 'sub-2'});
    expect(sp.linked, true);
  });

  test('errors keep the status and the problem code', () async {
    await expectLater(
      api((r) async => json({'code': 'member_already_linked', 'correlationId': 'c1'}, 409)).createPartner(name: 'A', memberSubject: 's'),
      throwsA(isA<ControlApiException>().having((e) => e.status, 'status', 409).having((e) => e.code, 'code', 'member_already_linked')),
    );
  });
}
