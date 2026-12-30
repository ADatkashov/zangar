import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/disputes_api.dart';
import 'package:zangar_control/disputes/models.dart';

Map<String, dynamic> dispute(String status, {String? resolution}) => {
  'id': 'd1',
  'bookingId': 'b1',
  'reason': 'no_show',
  'description': 'Мастер не приехал',
  'status': status,
  'resolution': resolution,
  'createdAt': '2026-12-08T12:30:00+05:00',
  'resolvedAt': null,
};

HttpDisputesApi api(
  Future<http.Response> Function(http.Request r) handler, [
  List<http.Request>? log,
]) => HttpDisputesApi(
  baseUrl: 'https://hs.test',
  send: (build) async {
    final r = build() as http.Request;
    log?.add(r);
    return handler(r);
  },
);

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('a message resent after a lost answer keeps its id; the next one gets its own', () async {
    final log = <http.Request>[];
    var lost = true;
    final disputes = api((r) async => lost ? throw http.ClientException('lost') : json({}, 201), log);
    await expectLater(disputes.sendMessage('d1', 'Уточните'), throwsA(anything));
    lost = false;
    await disputes.sendMessage('d1', 'Уточните ');
    await disputes.sendMessage('d1', 'Уточните');
    final ids = [for (final r in log) jsonDecode(r.body)['id'] as String];
    expect(ids[1], ids[0]);
    expect(ids[2], isNot(ids[1]));
  });

  test('open reads the Control queue from the contract path and maps the wire format', () async {
    final log = <http.Request>[];
    final l = await api((r) async => json([dispute('open')]), log).list();
    expect(
      '${log.single.method} ${log.single.url.path}',
      'GET /api/v1/control/disputes',
    );
    expect(
      (l.single.reason, l.single.status, l.single.isOpen, l.single.createdAt),
      ('no_show', DisputeStatus.open, true, DateTime(2026, 12, 8, 12, 30)),
    );
  });

  test('resolve posts the outcome name and the trimmed explanation, and returns the server answer', () async {
    final log = <http.Request>[];
    final d = await api(
      (r) async => json(dispute('resolved', resolution: 'Возврат')),
      log,
    ).resolve('d1', outcome: DisputeOutcome.resolved, resolution: '  Возврат ');
    expect(
      '${log.single.method} ${log.single.url.path}',
      'POST /api/v1/control/disputes/d1/resolve',
    );
    expect(jsonDecode(log.single.body), {
      'outcome': 'resolved',
      'resolution': 'Возврат',
    });
    expect((d.status, d.resolution), (DisputeStatus.resolved, 'Возврат'));
    await api(
      (r) async => json(dispute('rejected')),
      log,
    ).resolve('d1', outcome: DisputeOutcome.rejected, resolution: 'нет');
    expect(jsonDecode(log.last.body)['outcome'], 'rejected');
  });

  test('problem bodies become ControlApiException with the code; a 409 is "already decided"; a gateway page does not crash', () async {
    await expectLater(
      api(
        (r) async => json({
          'code': 'invalid_state',
          'message': 'x',
          'correlationId': 'c-1',
        }, 409),
      ).resolve('d1', outcome: DisputeOutcome.resolved, resolution: 'x'),
      throwsA(
        isA<ControlApiException>()
            .having((e) => e.alreadyDecided, 'alreadyDecided', true)
            .having((e) => e.correlationId, 'cid', 'c-1'),
      ),
    );
    await expectLater(
      api((r) async => json({'code': 'forbidden'}, 403)).list(),
      throwsA(
        isA<ControlApiException>().having(
          (e) => e.forbidden,
          'forbidden',
          true,
        ),
      ),
    );
    await expectLater(
      api((r) async => http.Response('<html>Bad gateway</html>', 502)).list(),
      throwsA(
        isA<ControlApiException>().having((e) => e.code, 'code', 'http_502'),
      ),
    );
  });

  test('the request timeout is bounded (a sleeping Render instance cannot hang the UI forever)', () async {
    final slow = HttpDisputesApi(
      baseUrl: 'https://hs.test',
      timeout: const Duration(milliseconds: 20),
      send: (b) => Future<http.Response>.delayed(
        const Duration(seconds: 1),
        () => http.Response('[]', 200),
      ),
    );
    await expectLater(slow.list(), throwsA(isA<Exception>()));
  });
}
