import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_pro/jobs/jobs_api.dart';

void main() {
  const stage = {'id': 's1', 'position': 1, 'title': 'Trap', 'status': 'in_progress', 'createdAt': '2026-12-14T09:00:00Z'};

  test('reads and writes the work report of the contract', () async {
    final sent = <String>[];
    final api = HttpJobsApi(
      baseUrl: 'https://api.test',
      send: (build) async {
        final r = build() as http.Request;
        sent.add('${r.method} ${r.url.path} ${r.body} ${r.headers['Idempotency-Key'] ?? ''}'.trim());
        final (code, body) = switch (r.method) {
          'GET' => (200, {'stages': [stage], 'masterComment': {'comment': 'Dry', 'updatedBy': 'pro'}}),
          'POST' => (201, stage),
          'PATCH' => (200, {...stage, 'status': 'done'}),
          _ => (200, {'comment': 'Done'}),
        };
        return http.Response(jsonEncode(body), code);
      },
    );

    final report = await api.workReport('j1');
    expect(report.stages.single.status, StageStatus.inProgress);
    expect((report.comment, report.done), ('Dry', 0));
    await api.addStage('j1', 'Trap', key: 'k-1');
    expect((await api.advanceStage('j1', 's1', StageStatus.done)).status, StageStatus.done);
    expect(await api.saveMasterComment('j1', 'Done'), 'Done');
    expect(sent, [
      'GET /api/v1/pro/jobs/j1/work-report',
      'POST /api/v1/pro/jobs/j1/stages {"title":"Trap"} k-1',
      'PATCH /api/v1/pro/jobs/j1/stages/s1 {"status":"done"}',
      'PUT /api/v1/pro/jobs/j1/master-comment {"comment":"Done"}',
    ]);
  });

  test('a report without a comment has none', () {
    final report = WorkReport.fromJson({'stages': <Object>[], 'masterComment': null});
    expect(report.stages, isEmpty);
    expect(report.comment, isNull);
  });
}
